local function organize_imports()
	local params = {
		command = "_typescript.organizeImports",
		arguments = { vim.api.nvim_buf_get_name(0) },
	}
	vim.lsp.buf.execute_command(params)
	vim.notify("Organizing imports...", vim.log.levels.INFO)
end

return {
	"neovim/nvim-lspconfig",
	dependencies = {
		{ "mason-org/mason.nvim", opts = {} },
		"mason-org/mason-lspconfig.nvim",
		"WhoIsSethDaniel/mason-tool-installer.nvim",
		{ "j-hui/fidget.nvim", opts = {} },
		"saghen/blink.cmp",
	},
	config = function()
		vim.api.nvim_create_autocmd("LspAttach", {
			group = vim.api.nvim_create_augroup("kickstart-lsp-attach", { clear = true }),
			callback = function(event)
				local map = function(keys, func, desc, mode)
					mode = mode or "n"
					vim.keymap.set(mode, keys, func, { buffer = event.buf, desc = "LSP: " .. desc })
				end

				map("<leader>oi", organize_imports, "[O]rganize [I]mports")
				map("<leader>rn", vim.lsp.buf.rename, "[R]e[n]ame")
				map("<A-.>", vim.lsp.buf.code_action, "[G]oto Code [A]ction", { "n", "x" })
				map("<leader>gr", require("telescope.builtin").lsp_references, "[G]oto [R]eferences")
				map("<leader>gi", require("telescope.builtin").lsp_implementations, "[G]oto [I]mplementation")
				map("<leader>gds", require("telescope.builtin").lsp_definitions, "[G]oto [D]efinition")
				map("<leader>gD", vim.lsp.buf.declaration, "[G]oto [D]eclaration")
				map("<leader>go", require("telescope.builtin").lsp_document_symbols, "Open Document Symbols")
				map("<leader>gO", require("telescope.builtin").lsp_dynamic_workspace_symbols, "Open Workspace Symbols")
				map("<leader>gt", require("telescope.builtin").lsp_type_definitions, "[G]oto [T]ype Definition")
				map("<leader>d", vim.diagnostic.open_float, "Open Floating [D]iagnostic")
				map("[d", function()
					vim.diagnostic.jump({ count = -1, float = true })
				end, "Show the Next [D]iagnostic")
				map("]d", function()
					vim.diagnostic.jump({ count = 1, float = true })
				end, "Show the Previous [D]iagnostic")
				map("<leader>D", "<cmd>Telescope diagnostics bufnr=0<CR>", "Show the diagnostics of the current file.")

				-- This function resolves a difference between neovim nightly (version 0.11) and stable (version 0.10)
				---@param client vim.lsp.Client
				---@param method vim.lsp.protocol.Method
				---@param bufnr? integer some lsp support methods only in specific files
				---@return boolean
				local function client_supports_method(client, method, bufnr)
					return client:supports_method(method, bufnr)
				end

				local client = vim.lsp.get_client_by_id(event.data.client_id)
				if
					client
					and client_supports_method(
						client,
						vim.lsp.protocol.Methods.textDocument_documentHighlight,
						event.buf
					)
				then
					local highlight_augroup = vim.api.nvim_create_augroup("kickstart-lsp-highlight", { clear = false })
					vim.api.nvim_create_autocmd({ "CursorHold", "CursorHoldI" }, {
						buffer = event.buf,
						group = highlight_augroup,
						callback = vim.lsp.buf.document_highlight,
					})

					vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI" }, {
						buffer = event.buf,
						group = highlight_augroup,
						callback = vim.lsp.buf.clear_references,
					})

					vim.api.nvim_create_autocmd("LspDetach", {
						group = vim.api.nvim_create_augroup("kickstart-lsp-detach", { clear = true }),
						callback = function(event2)
							vim.lsp.buf.clear_references()
							vim.api.nvim_clear_autocmds({ group = "kickstart-lsp-highlight", buffer = event2.buf })
						end,
					})
				end
				if
					client
					and client_supports_method(client, vim.lsp.protocol.Methods.textDocument_inlayHint, event.buf)
				then
					map("<leader>th", function()
						vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled({ bufnr = event.buf }))
					end, "[T]oggle Inlay [H]ints")
				end
			end,
		})

		-- Diagnostic Config
		vim.diagnostic.config({
			severity_sort = true,
			float = { border = "rounded", source = "if_many" },
			underline = { severity = vim.diagnostic.severity.ERROR },
			signs = vim.g.have_nerd_font and {
				text = {
					[vim.diagnostic.severity.ERROR] = "󰅚 ",
					[vim.diagnostic.severity.WARN] = "󰀪 ",
					[vim.diagnostic.severity.INFO] = "󰋽 ",
					[vim.diagnostic.severity.HINT] = "󰌶 ",
				},
			} or {},
			virtual_text = {
				source = "if_many",
				spacing = 2,
				format = function(diagnostic)
					local diagnostic_message = {
						[vim.diagnostic.severity.ERROR] = diagnostic.message,
						[vim.diagnostic.severity.WARN] = diagnostic.message,
						[vim.diagnostic.severity.INFO] = diagnostic.message,
						[vim.diagnostic.severity.HINT] = diagnostic.message,
					}
					return diagnostic_message[diagnostic.severity]
				end,
			},
		})

		local capabilities = require("blink.cmp").get_lsp_capabilities()
		local servers = {
			emmet_ls = {},
			tailwindcss = {},
			ts_ls = {},
			ruff = {
				init_options = {
					settings = {
						args = {},
					},
				},
				on_attach = function(client, bufnr)
					client.server_capabilities.diagnosticProvider = false
				end,
			},
			pyright = {
				settings = {
					python = {
						pythonPath = vim.fn.exepath("python"),
						analysis = {
							typeCheckingMode = "basic",
							diagnosticMode = "workspace",
							autoSearchPaths = true,
							useLibraryCodeForTypes = true,
							autoImportCompletions = true,
							diagnosticSeverityOverrides = {
								reportUnusedImport = "none",
								reportUnusedVariable = "none",
							},
						},
					},
				},
			},
			lua_ls = {
				settings = {
					Lua = {
						completion = {
							callSnippet = "Replace",
						},
					},
				},
			},
		}

		local ensure_installed = vim.tbl_keys(servers or {})
		vim.list_extend(ensure_installed, {
			"stylua",
		})

		require("mason-tool-installer").setup({ ensure_installed = ensure_installed })

		local lspconfig = require("lspconfig")
		for server_name, server_config in pairs(servers) do
			vim.lsp.enable(server_name)
			vim.lsp.config(server_name, server_config)
		end
	end,
}
