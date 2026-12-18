-- jdtls comes from Homebrew (`brew install jdtls`), not Mason: mason-registry's
-- jdtls 1.64.0 entry points at an Eclipse snapshot tarball that was deleted
-- (404), so Mason installs fail. Lombok is fetched separately to
-- ~/.local/share/lombok/lombok.jar since the brew formula doesn't ship it.
-- To go back to Mason once the registry is fixed: delete the lspconfig spec
-- below and the jdtls/lombok cmd override.
local lombok_jar = vim.fn.expand("~/.local/share/lombok/lombok.jar")

return {
  {
    "neovim/nvim-lspconfig",
    optional = true,
    opts = { servers = { jdtls = { mason = false } } },
  },
  {
    "mfussenegger/nvim-jdtls",
    optional = true,
    opts = function(_, opts)
      local jdtls = vim.fn.exepath("jdtls")
      -- LazyVim's cmd is { exepath("jdtls"), "--jvm-arg=-javaagent:$MASON/..." };
      -- rebuild it so neither part points into Mason.
      opts.cmd = { jdtls }
      if vim.fn.filereadable(lombok_jar) == 1 then
        table.insert(opts.cmd, "--jvm-arg=-javaagent:" .. lombok_jar)
      end
      if vim.fn.has("macunix") == 1 then
        local result = vim.system({ "/usr/libexec/java_home", "-v", "21+" }, { text = true }):wait()
        local home = result.code == 0 and vim.trim(result.stdout) or nil
        if home and vim.fn.executable(home .. "/bin/java") == 1 then
          -- The launcher otherwise prefers an inherited JAVA_HOME, even if old.
          vim.list_extend(opts.cmd, { "--java-executable", home .. "/bin/java" })
        end
      end
      -- Bundles already shipped by jdtls itself: <prefix>/libexec/plugins/ (brew)
      -- or <prefix>/plugins/ (Mason).
      local plugins = ""
      if jdtls ~= "" then
        local prefix = vim.fs.dirname(vim.fs.dirname(vim.uv.fs_realpath(jdtls) or jdtls))
        for _, dir in ipairs({ prefix .. "/libexec/plugins/", prefix .. "/plugins/" }) do
          if vim.fn.isdirectory(dir) == 1 then
            plugins = dir
            break
          end
        end
      end
      opts.jdtls = function(config)
        -- java-test ships executable/support jars alongside its OSGi bundles.
        -- Loading those as bundles fails; recent jdtls also ships ASM itself.
        local excluded = {
          ["com.microsoft.java.test.runner-jar-with-dependencies.jar"] = true,
          ["jacocoagent.jar"] = true,
        }
        config.init_options.bundles = vim.tbl_filter(function(jar)
          local name = vim.fs.basename(jar)
          return not excluded[name] and vim.fn.filereadable(plugins .. name) == 0
        end, config.init_options.bundles or {})
        return config
      end
    end,
  },
}
