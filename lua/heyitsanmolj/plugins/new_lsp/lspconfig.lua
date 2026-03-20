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

				-- Rename the variable under your cursor.
				--  Most Language Servers support renaming across files, etc.
				map("<leader>rn", vim.lsp.buf.rename, "[R]e[n]ame")

				-- Execute a code action, usually your cursor needs to be on top of an error
				-- or a suggestion from your LSP for this to activate.
				map("<A-.>", vim.lsp.buf.code_action, "[G]oto Code [A]ction", { "n", "x" })

				-- Find references for the word under your cursor.
				map("<leader>gr", require("telescope.builtin").lsp_references, "[G]oto [R]eferences")

				-- Jump to the implementation of the word under your cursor.
				--  Useful when your language has ways of declaring types without an actual implementation.
				map("<leader>gi", require("telescope.builtin").lsp_implementations, "[G]oto [I]mplementation")

				-- Jump to the definition of the word under your cursor.
				--  This is where a variable was first declared, or where a function is defined, etc.
				--  To jump back, press <C-t>.
				map("<leader>gds", require("telescope.builtin").lsp_definitions, "[G]oto [D]efinition")

				-- WARN: This is not Goto Definition, this is Goto Declaration.
				--  For example, in C this would take you to the header.
				map("<leader>gD", vim.lsp.buf.declaration, "[G]oto [D]eclaration")

				-- Fuzzy find all the symbols in your current document.
				--  Symbols are things like variables, functions, types, etc.
				map("<leader>go", require("telescope.builtin").lsp_document_symbols, "Open Document Symbols")

				-- Fuzzy find all the symbols in your current workspace.
				--  Similar to document symbols, except searches over your entire project.
				map("<leader>gO", require("telescope.builtin").lsp_dynamic_workspace_symbols, "Open Workspace Symbols")

				-- Jump to the type of the word under your cursor.
				--  Useful when you're not sure what type a variable is and you want to see
				--  the definition of its *type*, not where it was *defined*.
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

				-- The following two autocommands are used to highlight references of the
				-- word under your cursor when your cursor rests there for a little while.
				--    See `:help CursorHold` for information about when this is executed
				--
				-- When you move your cursor, the highlights will be cleared (the second autocommand).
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

				-- The following code creates a keymap to toggle inlay hints in your
				-- code, if the language server you are using supports them
				--
				-- This may be unwanted, since they displace some of your code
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

		-- Diagnostic Config - Optimized for performance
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
				-- Optimize: Only show virtual text for errors to reduce clutter
				severity = { min = vim.diagnostic.severity.ERROR },
				format = function(diagnostic)
					return diagnostic.message
				end,
			},
			-- Performance: Reduce update frequency
			update_in_insert = false,
		})
		-- Start with base capabilities and merge blink.cmp capabilities
		local base_capabilities = vim.lsp.protocol.make_client_capabilities()
		local blink_capabilities = require("blink.cmp").get_lsp_capabilities()
		local capabilities = vim.tbl_deep_extend("force", base_capabilities, blink_capabilities)

		-- Ensure position encoding is set for Neovim 0.11+
		capabilities.general = capabilities.general or {}
		capabilities.general.positionEncodings = { "utf-16", "utf-8" }

		-- Enable the following language servers
		--  Feel free to add/remove any LSPs that you want here. They will automatically be installed.
		--
		--  Add any additional override configuration in the following tables. Available keys are:
		--  - cmd (table): Override the default command used to start the server
		--  - filetypes (table): Override the default list of associated filetypes for the server
		--  - capabilities (table): Override fields in capabilities. Can be used to disable certain LSP features.
		--  - settings (table): Override the default settings passed when initializing the server.
		--
		local dartExcludedFolders = {
			-- vim.fn.expand("$HOME/AppData/Local/Pub/Cache"),
			-- vim.fn.expand("$HOME/.pub-cache"),
			-- vim.fn.expand("/opt/homebrew/"),
			-- vim.fn.expand("$HOME/tools/flutter/"),
		}

		--        For example, to see the options for `lua_ls`, you could go to: https://luals.github.io/wiki/settings/

		local servers = {
			clangd = {
				-- filetypes = { "cpp", "c" },
			},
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
			dartls = {
				cmd = {
					"dart",
					"language-server",
					"--protocol=lsp",
					-- "--port=8123",
					-- "--instrumentation-log-file=/Users/robertbrunhage/Desktop/lsp-log.txt",
				},
				filetypes = { "dart" },
				init_options = {
					onlyAnalyzeProjectsWithOpenFiles = false,
					suggestFromUnimportedLibraries = true,
					closingLabels = true,
					outline = false,
					flutterOutline = false,
				},
				settings = {
					dart = {
						analysisExcludedFolders = dartExcludedFolders,
						updateImportsOnRename = true,
						completeFunctionCalls = true,
						showTodos = true,
					},
				},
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

		-- Optimize: Check if formatting config exists before accessing it
		local status_ok, formatting_config = pcall(require, "heyitsanmolj.plugins.ui.formatting")
		local formatters = {}

		if status_ok and formatting_config.opts and formatting_config.opts.formatters_by_ft then
			local dict = formatting_config.opts.formatters_by_ft

			local function contains(tbl, val)
				for _, v in ipairs(tbl) do
					if v == val then
						return true
					end
				end
				return false
			end

			for _, value in pairs(dict) do
				for i = 1, #value do
					if not contains(formatters, value[i]) then
						table.insert(formatters, value[i])
					end
				end
			end
		end

		vim.list_extend(ensure_installed, formatters)

		ensure_installed = vim.tbl_filter(function(name)
			return name ~= "dartls"
		end, ensure_installed)

		require("mason-tool-installer").setup({ ensure_installed = ensure_installed })

		-- Use new vim.lsp.config API (nvim 0.11+)
		for server_name, server_config in pairs(servers) do
			-- vim.notify("Setting up LSP: " .. server_name, vim.log.levels.INFO)
			local final_config = vim.tbl_deep_extend("force", {
				capabilities = capabilities,
			}, server_config)

			vim.lsp.config[server_name] = final_config
			vim.lsp.enable(server_name)
		end

		-- require("mason-lspconfig").setup({
		-- 	ensure_installed = ensure_installed,
		-- 	automatic_installation = true,
		-- 	-- handlers = {
		-- 	-- 	function(server_name)
		-- 	-- 		local server = servers[server_name] or {}
		-- 	-- 		-- This handles overriding only values explicitly passed
		-- 	-- 		-- by the server configuration above. Useful when disabling
		-- 	-- 		-- certain features of an LSP (for example, turning off formatting for ts_ls)
		-- 	-- 		server.capabilities = vim.tbl_deep_extend("force", {}, capabilities, server.capabilities or {})
		-- 	-- 		require("lspconfig")[server_name].setup(server)
		-- 	-- 	end,
		-- 	-- },
		-- })
	end,
}
