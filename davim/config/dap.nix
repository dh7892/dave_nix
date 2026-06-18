{
  plugins.dap = {
    enable = true;
      signs = {
          dapBreakpoint = {
            text = "🔴";
            texthl = "DapBreakpoint";
          };
          dapBreakpointCondition = {
            text = "🔶";
            texthl = "DapBreakpointCondition";
          };
          dapLogPoint = {
            text = "◆";
            texthl = "DapLogPoint";
          };
          dapStopped = {
            text = "▶";
            texthl = "DapStopped";
          };
        };
  };
  plugins.dap-python.enable = true;
  plugins.dap-ui.enable = true;
  plugins.dap-virtual-text.enable = true;
}
