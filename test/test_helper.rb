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
    assert_select "form.report-period > .report-period-dates.hidden label[for=report_period_to]", :text => "do"
    assert_select "form.report-period strong, form.report-period a.report-period-whole-year", 0
    assert_select "button#report_period_from[aria-label^='Okres od:'], button#report_period_to[aria-label^='Okres do:']", 2
  end

  def assert_part_of_year(from, to)
    assert_response :success
    assert_select "form.report-period.alert.alert-warning", 1
    assert_select "form.report-period .report-period-toggle, form.report-period .hidden", 0
    assert_select "form.report-period > strong + a.report-period-whole-year + .report-period-dates", 1
    assert_select "form.report-period > strong", :text => "Pokazano tylko część roku."
    assert_select "form.report-period > .report-period-dates label[for=report_period_from]", :text => "od"
    assert_select "form.report-period > .report-period-dates label[for=report_period_to]", :text => "do"
    assert_select "button#report_period_from[aria-label^='Okres od:'], button#report_period_to[aria-label^='Okres do:']", 2
    assert_select "form.report-period input[name=from][value=?]", from
    assert_select "form.report-period input[name=to][value=?]", to
    assert_select "form.report-period > a.report-period-whole-year[href*='from=#{from[0, 4]}-01-01'][href*='to=#{from[0, 4]}-12-31']", :text => "Pokaż cały rok"
  end

  def assert_entries_outside_period(text)
    if text.nil?
      assert_select "tr.report-period-hidden", 0
    else
      assert_select "table tr:last-child.report-period-hidden > td", :text => /\A\s*#{Regexp.escape(text)}\s+Pokaż cały rok\s*\z/
      assert_select "tr.report-period-hidden a.report-period-whole-year[href=?]", css_select("form.report-period > a.report-period-whole-year").first["href"], :text => "Pokaż cały rok"
    end
  end

  def assert_export_menu(label, items)
    menu = css_select(".btn-group").find { |group| group.at_css("button.dropdown-toggle")&.text&.gsub(/[[:space:]]/, "") == label }
    assert_not_nil menu, "there should be a menu #{label}"
    assert_equal items, menu.css("ul.dropdown-menu > li > a").map { |link| [link.text, link["href"]] }
  end

  def with_printouts_as_html
    pdf_from_string = WickedPdf.instance_method(:pdf_from_string)
    WickedPdf.send(:define_method, :pdf_from_string) { |html, *| html }
    yield
  ensure
    WickedPdf.send(:define_method, :pdf_from_string, pdf_from_string)
  end
end
