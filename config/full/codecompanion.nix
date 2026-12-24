{
  pkgs,
  lib,
  opts,
  mkKey,
  specObj,
  ...
}:
let
  inherit (mkKey) mkKeymap;

  # CodeCompanion only falls back to a "single" border, so borrow winborder while the float opens
  showToolCall = # lua
    ''
      function(chat)
        local winborder = vim.o.winborder
        vim.o.winborder = "${opts.border}"
        local ok, err = pcall(require("codecompanion.interactions.chat.ui.tool_calls").show, chat)
        vim.o.winborder = winborder
        if not ok then
          error(err)
        end
      end
    '';

  opencodeExe = lib.getExe pkgs.opencode;

  opencodeCmd =
    if pkgs.stdenv.hostPlatform.isDarwin then
      ''
        local uv = vim.uv
        local cwd = uv.fs_realpath(vim.fn.getcwd())
        local conf = uv.fs_realpath((vim.env.XDG_CONFIG_HOME or (vim.env.HOME .. "/.config")) .. "/opencode")
          or "/var/empty"
        local scratch = vim.fn.tempname() -- throwaway $HOME, deleted when nvim exits
        vim.fn.mkdir(scratch .. "/.config/opencode", "p")
        scratch = uv.fs_realpath(scratch)
        local own = { node_modules = true, ["package.json"] = true, ["bun.lock"] = true, [".gitignore"] = true }
        for name in vim.fs.dir(conf) do
          if not own[name] then
            uv.fs_symlink(conf .. "/" .. name, scratch .. "/.config/opencode/" .. name)
          end
        end
        local cmd = {
          "/usr/bin/sandbox-exec",
          "-D", "CWD=" .. cwd, "-D", "SCRATCH=" .. scratch, "-D", "CONFIG=" .. conf,
          "-p", [[
            (version 1)
            (allow default)
            (deny file-write*)
            (deny file-read-data file-read-xattr
              (subpath "/Users") (subpath "/Volumes")
              (subpath "/private/tmp") (subpath "/private/var/folders"))
            (allow file-read-data file-read-xattr
              (subpath (param "CWD")) (subpath (param "SCRATCH")) (subpath (param "CONFIG")))
            (allow file-write* (subpath (param "CWD")) (subpath (param "SCRATCH")))
            (allow file-write* (literal "/dev/null") (literal "/dev/zero") (literal "/dev/dtracehelper")
              (regex #"^/dev/fd/"))
            (deny network-outbound (remote unix-socket))
            (allow network-outbound (remote unix-socket (path-literal "/private/var/run/mDNSResponder")))
            (allow network-outbound (remote unix-socket (path-literal "/nix/var/nix/daemon-socket/socket")))
          ]],
          "/usr/bin/env", "-i", "HOME=" .. scratch, "TMPDIR=" .. scratch,
        }
        for _, k in ipairs({ "PATH", "NIX_SSL_CERT_FILE", "LANG", "ANTHROPIC_API_KEY", "OPENAI_API_KEY" }) do
          if vim.env[k] then table.insert(cmd, k .. "=" .. vim.env[k]) end
        end
        vim.list_extend(cmd, { "${opencodeExe}", "acp" })
      ''
    else
      ''
        local cwd = vim.fn.shellescape(vim.fn.getcwd())
        local conf = (vim.env.XDG_CONFIG_HOME or (vim.env.HOME .. "/.config")) .. "/opencode"
        local cmd = {
          "systemd-run", "--user", "--pipe", "--collect", "--quiet",
          "--setenv=HOME=/tmp/home",
          "-p", "ProtectSystem=strict",
          "-p", "ProtectHome=tmpfs",
          "-p", "PrivateTmp=yes",
          "-p", "InaccessiblePaths=/var",
          "-p", "NoNewPrivileges=yes",
          "-p", "PrivateDevices=yes",
          "-p", "ProtectKernelTunables=yes",
          "-p", "ProtectKernelModules=yes",
          "-p", "ProtectControlGroups=yes",
          "-p", "BindReadOnlyPaths=-" .. conf .. ":/tmp/home/.config/opencode",
          "-p", "BindPaths=" .. cwd,
          "--",
          "${opencodeExe}", "acp",
        }
      '';
in
{
  plugins = {
    codecompanion = {
      enable = true;
      settings = {
        adapters = {
          acp = {
            opencode = {
              __raw = ''
                function()
                  ${opencodeCmd}
                  return require("codecompanion.adapters").extend("opencode", {
                    commands = { default = cmd },
                    opts = { verbose_output = true },
                  })
                end
              '';
            };
          };
        };
        opts = {
          #log_level = "TRACE";
          send_code = true;
          use_default_actions = true;
          use_default_prompts = true;
          context_management = {
            editing = {
              trigger = 0.65;
            };
            compaction = {
              trigger = 0.85;
            };
          };
        };
        display = {
          chat = {
            window = {
              buflisted = true;
            };
          };
        };
        interactions = {
          chat = {
            adapter = "opencode";
            keymaps = {
              tool_call_details = {
                modes.n = "K";
                callback.__raw = showToolCall;
                description = "Show the tool call under the cursor";
              };
            };
          };
        };
      };
    };
  };

  globals = {
  };

  autoCmd = [
    {
      event = [ "CursorHold" ];
      desc = "codecompanion show tool call details on CursorHold";
      callback =
        lib.nixvim.mkRaw # lua
          ''
            function(args)
              if vim.bo[args.buf].filetype ~= "codecompanion" then
                return
              end
              local chat = require("codecompanion").buf_get_chat(args.buf)
              if chat then
                (${showToolCall})(chat)
              end
            end
          '';
    }
  ];

  wKeyList = [
    (specObj [
      "<leader>C"
      ""
      "CodeCompanion"
    ])
  ];
  keymaps = [
    (mkKeymap "n" "<leader>Cc" "<cmd>:CodeCompanionChat<cr>" "chat")
    (mkKeymap "n" "<leader>Ca" "<cmd>:CodeCompanionActions<cr>" "actions")
  ];
}
