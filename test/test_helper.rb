ENV["RAILS_ENV"] = "test"
require File.expand_path('../../config/environment', __FILE__)
require 'rails/test_help'

class ActiveSupport::TestCase

  # Setup all fixtures in test/fixtures/*.(yml|csv) for all tests in alphabetical order.
  #
  # Note: You'll currently still have to declare fixtures explicitly in integration tests
  # -- they do not yet inherit this setting
  fixtures :all

  # Add more helper methods to be used by all tests here...
  def assert_unauthorized
    assert @response.response_code == 302 && I18n.t(:"unauthorized.default") == flash[:alert]
  end

end

class ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  def assert_whole_year
    assert_response :success
    assert_select "form.report-period", 1
    assert_select "form.report-period.alert", 0
    assert_select "form.report-period > button.report-period-toggle[type=button][aria-expanded=false]", :text => "cały rok"
    assert_select "form.report-period > .report-period-dates.hidden label[for=report_period_from]", :text => "Okres od"
  end

  def assert_part_of_year(from, to)
    assert_response :success
    assert_select "form.report-period.alert.alert-warning", 1
    assert_select "form.report-period .report-period-toggle, form.report-period .hidden", 0
    assert_select "form.report-period label[for=report_period_from]", :text => "Część roku: od"
    assert_select "form.report-period input[name=from][value=?]", from
    assert_select "form.report-period input[name=to][value=?]", to
    assert_select "form.report-period > a.report-period-whole-year[href*='from=#{from[0, 4]}-01-01'][href*='to=#{from[0, 4]}-12-31']", :text => "Pokaż cały rok"
  end
end
