# frozen_string_literal: true

require "spec_helper"

ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
abort("The Rails environment is running in production mode!") if Rails.env.production?

require "rspec/rails"

Rails.root.glob("spec/support/**/*.rb").sort.each { |file| require file }

begin
  ActiveRecord::Migration.maintain_test_schema!
rescue ActiveRecord::PendingMigrationError => error
  abort error.to_s.strip
end

RSpec.configure do |config|
  config.fixture_paths = [Rails.root.join("test/fixtures")]
  config.use_transactional_fixtures = true
  config.infer_spec_type_from_file_location!
  config.filter_rails_from_backtrace!
  config.before(:each, type: :system) do |example|
    viewport = example.metadata[:playwright_viewport]
    width, height = viewport || [1400, 1400]
    driven_by :playwright,
              options: {
                name: viewport ? :playwright_mobile : :playwright,
                browser_type: :chromium,
                headless: true,
                playwright_cli_executable_path: Rails.root.join("node_modules/.bin/playwright").to_s,
                viewport: { width: width, height: height }
              }
  end
end
