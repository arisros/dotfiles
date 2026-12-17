-- In-process LSP server: go-to-definition for fragment expressions and ${variables}.
local M = {}

local function templates_root(path)
	return path:match("^(.*/templates)/")
end

local function attribute_at(line, col)
	local from = 1
	while true do
		local first, last, name, value = line:find('(th[:%-]%a+)="([^"]*)"', from)
		if not first then
			return nil
		end
		if col >= first and col <= last then
			return name:sub(4), value, last - #value
		end
		from = last + 1
	end
end

local function reference_at(line, col)
	local name, value, value_start = attribute_at(line, col)
	if not name then
		return nil
	end

	local expression
	for start, body in value:gmatch("()~{([^}]*)") do
		if not expression or value_start + start - 1 <= col then
			expression = body
		end
	end
	if not expression and (name == "replace" or name == "insert" or name == "include") then
		expression = value
	end
	if not expression then
		return nil
	end

	local template, fragment = expression:match("^%s*([%w_/%.%-]*)%s*::%s*([%w_%-]+)")
	if not template then
		template = expression:match("^%s*([%w_/%.%-]+)%s*$")
	end
	return template, fragment
end

local function read_lines(path)
	local buf = vim.fn.bufnr(path)
	if buf ~= -1 and vim.api.nvim_buf_is_loaded(buf) then
		return vim.api.nvim_buf_get_lines(buf, 0, -1, false)
	end
	return vim.fn.readfile(path)
end

local function location(path, text, offset, base_row, base_col)
	local before = text:sub(1, offset - 1)
	local _, rows = before:gsub("\n", "")
	local prefix = before:match("[^\n]*$")
	local character = vim.str_utfindex(prefix, "utf-16") + (rows == 0 and base_col or 0)
	local position = { line = base_row + rows, character = character }
	return { uri = vim.uri_from_fname(path), range = { start = position, ["end"] = position } }
end

local function variable_at(line, col)
	for start, body in line:gmatch("()[%$]{([^}]*)}") do
		local offset = col - start - 1
		if offset >= 1 and offset <= #body then
			local _, quotes = body:sub(1, offset):gsub("'", "")
			if quotes % 2 == 1 then
				return nil
			end
			for first, chain, last in body:gmatch("()([%a_][%w_%.]*)()") do
				if offset >= first and offset < last and not body:sub(first - 1, first - 1):match("[#%.%d]") then
					return chain:match("^[%w_]+")
				end
			end
		end
	end
end

local function declared_in(attribute, value, name)
	if attribute == "each" then
		local first, item, second, status = value:match("^%s*()([%w_]+)%s*,?%s*()([%w_]*)%s*:")
		if item == name or (item and status == "" and item .. "Stat" == name) then
			return first
		end
		return status == name and second or nil
	elseif attribute == "with" then
		return (value:find("%f[%w_]" .. name .. "%s*=[^=]"))
	elseif attribute == "fragment" then
		local params = value:match("%(()")
		return params and (value:find("%f[%w_]" .. name .. "%f[^%w_]", params))
	end
end

-- Walks outwards through the enclosing tags, so an inner th:each wins over an outer one.
local function local_definition(path, buf, row, col, name)
	local ok, parser = pcall(vim.treesitter.get_parser, buf, "html")
	if not ok or not parser then
		return nil, false
	end
	local in_fragment = false
	local node = parser:parse()[1]:root():named_descendant_for_range(row, col, row, col)
	while node do
		local tag = node:type():match("element$") and node:named_child(0)
		for attribute in (tag and tag:iter_children() or function() end) do
			local key, quoted = attribute:named_child(0), attribute:named_child(1)
			local value = quoted and quoted:type() == "quoted_attribute_value" and quoted:named_child(0)
			local kind = value and vim.treesitter.get_node_text(key, buf):match("^th:(%a+)$")
			if kind then
				in_fragment = in_fragment or kind == "fragment"
				local text = vim.treesitter.get_node_text(value, buf)
				local offset = declared_in(kind, text, name)
				if offset then
					local value_row, value_col = value:start()
					local line = vim.api.nvim_buf_get_lines(buf, value_row, value_row + 1, false)[1]
					return location(path, text, offset, value_row, vim.str_utfindex(line, "utf-16", value_col))
				end
			end
		end
		node = node:parent()
	end
	return nil, in_fragment
end

local java_declarations = {
	'add%a*Attribute%s*%(%s*()"([%w_]+)"',
	'addObject%s*%(%s*()"([%w_]+)"',
	'@ModelAttribute%s*%(%s*()"([%w_]+)"',
	'@ModelAttribute%s*%(%s*name%s*=%s*()"([%w_]+)"',
}

local function controller_definitions(path, name, any_view)
	local root = templates_root(path)
	local java = root:gsub("/resources/templates$", "/java")
	local view = path:sub(#root + 2):gsub("%.html$", "")
	local own, all = {}, {}
	for _, file in ipairs(vim.fn.globpath(java, "**/*.java", true, true)) do
		local text = table.concat(read_lines(file), "\n")
		local renders = text:find('"' .. view .. '"', 1, true) or text:find('"' .. view .. " ::", 1, true)
		for _, pattern in ipairs(java_declarations) do
			for offset, declared in text:gmatch(pattern) do
				if declared == name then
					local found = location(file, text, offset + 1, 0, 0)
					all[#all + 1] = found
					if renders then
						own[#own + 1] = found
					end
				end
			end
		end
	end
	return (#own > 0 and not any_view) and own or all
end

local function variable_definition(path, uri, row, col, name)
	local buf = vim.uri_to_bufnr(uri)
	local found, in_fragment = local_definition(path, buf, row, col, name)
	if found then
		return found
	end
	-- A fragment is rendered by every page that includes it, not only by the view of its own file.
	local controllers = controller_definitions(path, name, in_fragment)
	return #controllers > 0 and controllers or nil
end

local function definition(params)
	local path = vim.uri_to_fname(params.textDocument.uri)
	local line = read_lines(path)[params.position.line + 1] or ""
	local col = vim.str_byteindex(line, "utf-16", params.position.character, false) + 1

	local name = variable_at(line, col)
	local found = name and variable_definition(path, params.textDocument.uri, params.position.line, col - 1, name)
	if found then
		return found
	end

	local template, fragment = reference_at(line, col)
	if not template then
		return nil
	end

	local target = path
	if template ~= "" and template ~= "this" then
		target = ("%s/%s.html"):format(templates_root(path), (template:gsub("^/", ""):gsub("%.html$", "")))
	end
	if vim.fn.filereadable(target) == 0 then
		return nil
	end

	local row, character = 0, 0
	if fragment then
		row = nil
		for index, text in ipairs(read_lines(target)) do
			local start, name = text:match('th[:%-]fragment="%s*()([%w_%-]+)')
			if name == fragment then
				row, character = index - 1, vim.str_utfindex(text, "utf-16", start - 1)
				break
			end
		end
		if not row then
			return nil
		end
	end

	local position = { line = row, character = character }
	return { uri = vim.uri_from_fname(target), range = { start = position, ["end"] = position } }
end

local function server()
	local closing = false
	local id = 0
	return {
		request = function(method, params, callback)
			id = id + 1
			local result
			if method == "initialize" then
				result = { capabilities = { definitionProvider = true } }
			elseif method == "textDocument/definition" then
				result = definition(params)
			end
			callback(nil, result)
			return true, id
		end,
		notify = function()
			return true
		end,
		is_closing = function()
			return closing
		end,
		terminate = function()
			closing = true
		end,
	}
end

function M.setup()
	vim.lsp.config("thymeleaf", {
		cmd = server,
		filetypes = { "html" },
		root_dir = function(buf, on_dir)
			local root = templates_root(vim.api.nvim_buf_get_name(buf))
			if root then
				on_dir(root)
			end
		end,
	})
	vim.lsp.enable("thymeleaf")
end

return M
