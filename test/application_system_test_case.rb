require "test_helper"

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  driven_by :playwright,
            options: {
              browser_type: :chromium,
              headless: true,
              playwright_cli_executable_path: Rails.root.join("node_modules/.bin/playwright").to_s,
              viewport: { width: 1400, height: 1400 }
            }
end
