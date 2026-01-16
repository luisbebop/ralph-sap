# frozen_string_literal: true

require "test_helper"

class SettingsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @company = companies(:default)
    @user = users(:default)
    @user.update!(company: @company, current_company: @company)
    sign_in @user
  end

  test "should get index" do
    get settings_url
    assert_response :success
    assert_select "h1", "Configuracoes"
  end

  test "should update user settings" do
    patch settings_url, params: { user: { name: "Novo Nome" } }
    assert_redirected_to settings_path
    @user.reload
    assert_equal "Novo Nome", @user.name
  end

  test "should show user info on settings page" do
    get settings_url
    assert_response :success
    assert_select "input[name='user[name]'][value=?]", @user.name
    assert_select "input[name='user[email]'][value=?]", @user.email
  end

  test "should require authentication" do
    sign_out @user
    get settings_url
    assert_redirected_to new_user_session_path
  end
end
