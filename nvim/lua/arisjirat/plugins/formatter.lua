local function build_mentions(dirname, word)
	local builds = vim.fs.find(
		{ "pom.xml", "build.gradle", "build.gradle.kts" },
		{ upward = true, path = dirname, limit = math.huge }
	)
	for _, build in ipairs(builds) do
		if table.concat(vim.fn.readfile(build), "\n"):find(word, 1, true) then
			return true
		end
	end
	return false
end

local function is_thymeleaf(buf)
	for _, line in ipairs(vim.api.nvim_buf_get_lines(buf, 0, -1, false)) do
		if line:find("xmlns:th", 1, true) or line:find('[%s"]th:[%w%-]+=') then
			return true
		end
	end
	return false
end

return {
	"stevearc/conform.nvim",
	event = { "BufReadPre", "BufNewFile" },
	config = function()
		local conform = require("conform")
		conform.setup({
			formatters = {
				["palantir-java-format"] = {
					-- Spotless's palantir step leaves long strings alone; the CLI reflows them by default.
					prepend_args = { "--skip-reflowing-long-strings" },
					condition = function(_, ctx)
						return build_mentions(ctx.dirname, "palantir")
					end,
				},
				prettier_html = {
					inherit = "prettier",
					condition = function(_, ctx)
						return not is_thymeleaf(ctx.buf)
					end,
				},
				templ_fmt = {
					command = "templ",
					args = { "fmt", "$FILENAME" },
					stdin = false,
				},
				kulala = {
					command = "kulala-fmt",
					args = { "format", "$FILENAME" },
					stdin = false,
				},
				indentfix = {
					command = "sed",
					args = { "-i", "s/  /    /g" },
					stdin = false,
				},
				["blade-formatter"] = {
					command = "blade-formatter",
					args = { "--stdin" },
					stdin = true,
				},
				csharpier = {
					command = vim.fn.expand("~/.dotnet/tools/csharpier"),
					args = { "format" },
					stdin = true,
				},
				prettier_yaml = {
					command = "prettier",
					args = {
						"--no-semi",
						"--arrow-parens=avoid",
						"--single-quote=true",
						"--stdin-filepath",
						"$FILENAME",
					},
					stdin = true,
				},
				prettierdd = {
					command = "npx",
					args = { "prettier", "--stdin-filepath", "$FILENAME" },
					stdin = true,
				},
			},
			formatters_by_ft = {
				c = { "clang_format" },
				cpp = { "clang_format" },
				cs = { "csharpier" },
				php = { "pint", "php_cs_fixer" },
				blade = { "blade-formatter" },
				javascript = { "prettier" },
				typescript = { "prettier" },
				typescriptreact = { "prettier" },
				javascriptreact = { "prettier" },
				css = { "prettier" },
				scss = { "prettier" },
				html = { "prettier_html" },
				java = { "palantir-java-format" },
				astro = { "prettier" },
				json = { "prettier" },
				yaml = { "prettier_yaml" },
				markdown = { "prettier" },
				lua = { "stylua" },
				dart = { "dart_format" },
				bash = { "beautysh" },
				sh = { "beautysh" },
				go = { "gofmt" },
				rust = { "rustfmt" },
				http = { "kulala" },
				templ = { "templ_fmt" },
			},
			format_on_save = {
				enabled = true,
				async = false,
				timeout = 1000,
			},
		})

		vim.keymap.set({ "n", "v" }, "<leader>cf", function()
			conform.format({
				lsp_fallback = true,
				async = false,
				timeout = 1000,
			})
		end)
	end,
}
