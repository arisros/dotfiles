return {
	"arisros/ytta-porter.nvim",
	version = "*",
	event = "VeryLazy",
	opts = {},
	keys = {
		{ "<leader>aq", "<Cmd>YttaPorter ask<CR>", mode = { "n", "x" }, desc = "Ask the agent about this" },
		{ "<leader>ai", "<Cmd>YttaPorter do<CR>", mode = { "n", "x" }, desc = "Have the agent change this" },
		{ "<leader>ah", "<Cmd>YttaPorter suggest<CR>", mode = { "n", "x" }, desc = "Suggest, I type it" },
		{ "<leader>ak", "<Cmd>YttaPorter check<CR>", mode = { "n", "x" }, desc = "Check what I typed" },
		{ "<leader>ae", "<Cmd>YttaPorter edits<CR>", desc = "Review the agents' edits" },
		{ "<leader>aH", "<Cmd>YttaPorter coach<CR>", desc = "Toggle coach mode" },
		{ "<leader>ap", "<Cmd>YttaPorter focus<CR>", desc = "Go to the agent" },
	},
}
