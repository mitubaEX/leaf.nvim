if vim.g.loaded_leaf_nvim then
	return
end
vim.g.loaded_leaf_nvim = true

vim.api.nvim_create_user_command("LeafToggle", function()
	require("leaf").toggle()
end, { desc = "Toggle leaf markdown preview" })
