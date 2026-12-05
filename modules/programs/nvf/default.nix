{inputs, ...}: {
  imports = [
    inputs.nvf.homeManagerModules.default
    ./languages.nix
  ];

  programs.nvf = {
    enable = true;
    enableManpages = true;

    settings.vim = {
      viAlias = false;
      vimAlias = true;
      enableLuaLoader = true;
      searchCase = "smart";

      options = let
        indentWidth = 2;
      in {
        autoindent = true;
        shiftwidth = indentWidth;
        tabstop = indentWidth;

        backup = false;
        writebackup = false;
        swapfile = false;

        mouse = "nv";
        mousemodel = "extend";
        clipboard = "unnamedplus";

        winborder = "single";
        completeopt = "menuone,noselect,fuzzy,popup";
      };

      theme = {
        enable = true;
        name = "catppuccin";
        style = "auto";
        transparent = false;
      };

      diagnostics = {
        enable = true;
        config.virtual_text = true;
      };

      lsp = {
        enable = true;
        formatOnSave = false;
      };

      mini.icons.enable = true;

      binds.whichKey = {
        enable = true;
        register = {
          "<leader>c" = "+Code";
          "<leader>g" = "+Git";
          "<leader>h" = "+Hunks";
          "<leader>s" = "+Search";
        };
      };

      git.gitsigns = {
        enable = true;
        codeActions.enable = false;
      };

      utility = {
        oil-nvim = {
          enable = true;
          setupOpts = {
            default_file_explorer = true;
            constrain_cursor = "editable";
            skip_confirm_for_simple_edits = true;
            prompt_save_on_select_new_entry = true;
            delete_to_trash = true;
            watch_for_changes = false;
            columns = ["icon"];
            view_options.show_hidden = false;
            float = {
              padding = 3;
              border = "rounded";
            };
          };
        };

        snacks-nvim = {
          enable = true;
          setupOpts = {
            bigfile.enabled = true;
            quickfile.enabled = true;
            picker.enabled = true;
            explorer = {
              enabled = true;
              replace_netrw = false;
            };
            gitbrowse.enabled = true;
          };
        };
      };

      luaConfigRC = {
        lspCompletion = ''
          vim.api.nvim_create_autocmd("LspAttach", {
            group = vim.api.nvim_create_augroup("native_lsp_completion", { clear = true }),
            callback = function(ev)
              local client = vim.lsp.get_client_by_id(ev.data.client_id)
              if client and client:supports_method("textDocument/completion") then
                vim.lsp.completion.enable(true, client.id, ev.buf, { autotrigger = true })
              end
            end,
          })
        '';

        customFunctions = ''
          function SendContextToClipboard()
            local file_path = vim.fn.expand("%:p")
            local start_line = vim.fn.getpos("'<")[2]
            local end_line = vim.fn.getpos("'>")[2]
            local lines = vim.api.nvim_buf_get_lines(0, start_line - 1, end_line, false)

            local out = {
              "-- File: " .. file_path,
              "-- Lines: " .. start_line .. "-" .. end_line,
              "",
            }
            for i, line in ipairs(lines) do
              out[#out + 1] = (start_line + i - 1) .. ": " .. line
            end

            vim.fn.setreg("+", table.concat(out, "\n") .. "\n")
            print("Context copied to clipboard!")
          end
        '';
      };

      keymaps = [
        # Files and search (snacks.picker)
        {
          key = "<leader> ";
          mode = "n";
          lua = true;
          action = "function() Snacks.picker.files() end";
          desc = "Find files";
        }
        {
          key = "<leader>sb";
          mode = "n";
          lua = true;
          action = "function() Snacks.picker.buffers() end";
          desc = "Search buffers";
        }
        {
          key = "<leader>sg";
          mode = "n";
          lua = true;
          action = "function() Snacks.picker.grep() end";
          desc = "Search grep";
        }
        {
          key = "<leader>sw";
          mode = ["n" "x"];
          lua = true;
          action = "function() Snacks.picker.grep_word() end";
          desc = "Search word or selection";
        }
        {
          key = "<leader>sr";
          mode = "n";
          lua = true;
          action = "function() Snacks.picker.registers() end";
          desc = "Search registers";
        }
        {
          key = "<leader>s.";
          mode = "n";
          lua = true;
          action = "function() Snacks.picker.resume() end";
          desc = "Resume last search";
        }
        {
          key = "<leader>ss";
          mode = "n";
          lua = true;
          action = "function() Snacks.picker.lsp_symbols() end";
          desc = "Document symbols";
        }
        {
          key = "<leader>sS";
          mode = "n";
          lua = true;
          action = "function() Snacks.picker.lsp_workspace_symbols() end";
          desc = "Workspace symbols";
        }
        {
          key = "<leader>s/";
          mode = "n";
          lua = true;
          action = "function() Snacks.picker.pickers() end";
          desc = "All pickers";
        }
        {
          key = "<leader>xx";
          mode = "n";
          lua = true;
          action = "function() Snacks.picker.diagnostics() end";
          desc = "Diagnostics";
        }

        # Explorers
        {
          key = "-";
          mode = "n";
          lua = true;
          action = "require('oil').open";
          desc = "Open Oil";
        }
        {
          key = "<leader>e";
          mode = "n";
          lua = true;
          action = "function() Snacks.explorer() end";
          desc = "Toggle explorer";
        }

        # LSP navigation and actions
        {
          key = "gd";
          mode = "n";
          lua = true;
          action = "function() Snacks.picker.lsp_definitions() end";
          desc = "Goto definition";
        }
        {
          key = "gr";
          mode = "n";
          lua = true;
          nowait = true;
          action = "function() Snacks.picker.lsp_references() end";
          desc = "References";
        }
        {
          key = "gI";
          mode = "n";
          lua = true;
          action = "function() Snacks.picker.lsp_implementations() end";
          desc = "Goto implementation";
        }
        {
          key = "gy";
          mode = "n";
          lua = true;
          action = "function() Snacks.picker.lsp_type_definitions() end";
          desc = "Goto type definition";
        }
        {
          key = "gD";
          mode = "n";
          lua = true;
          action = "vim.lsp.buf.declaration";
          desc = "Goto declaration";
        }
        {
          key = "K";
          mode = "n";
          lua = true;
          action = "vim.lsp.buf.hover";
          desc = "Hover";
        }
        {
          key = "gK";
          mode = "n";
          lua = true;
          action = "vim.lsp.buf.signature_help";
          desc = "Signature help";
        }
        {
          key = "<c-k>";
          mode = "i";
          lua = true;
          action = "vim.lsp.buf.signature_help";
          desc = "Signature help";
        }
        {
          key = "<c-space>";
          mode = "i";
          lua = true;
          action = "vim.lsp.completion.get";
          desc = "Trigger LSP completion";
        }
        {
          key = "<leader>ca";
          mode = ["n" "x"];
          lua = true;
          action = "vim.lsp.buf.code_action";
          desc = "Code action";
        }
        {
          key = "<leader>cr";
          mode = "n";
          lua = true;
          action = "vim.lsp.buf.rename";
          desc = "Rename";
        }

        # Git
        {
          key = "<leader>gB";
          mode = "n";
          action = "<cmd>Gitsigns blame<CR>";
          desc = "Git blame";
        }
        {
          key = "<leader>go";
          mode = ["n" "x"];
          lua = true;
          action = "function() Snacks.gitbrowse() end";
          desc = "Git browse";
        }
        {
          key = "<leader>gs";
          mode = "n";
          lua = true;
          action = "function() Snacks.picker.git_status() end";
          desc = "Git status";
        }

        # Utilities
        {
          key = "<leader>ctx";
          mode = "v";
          lua = true;
          action = "SendContextToClipboard";
          desc = "Copy code context to clipboard";
        }
      ];
    };
  };
}
