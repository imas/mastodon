# frozen_string_literal: true

module WebFormBotRejectionConcern
  extend ActiveSupport::Concern

  BOT_USERNAME_REGEX = /\Ams[0-9a-f]{16}\z/
  BOT_REASON = 'I would like to join this community and follow interesting people.' # rubocop:disable I18n/RailsI18n/DecorateString

  private

  def reject_web_form_bot
    username = sign_up_params.dig(:account_attributes, :username)
    reason = sign_up_params.dig(:invite_request_attributes, :text)
    return unless BOT_USERNAME_REGEX.match?(username.to_s) && reason == BOT_REASON

    Rails.logger.info("Rejected web form bot sign-up: username=#{username} ip=#{request.remote_ip}")

    session[:rejected_bot_email] = sign_up_params[:email]
    redirect_to auth_setup_path
  end

  # 本物の登録ではログイン済みになって確認メールの案内が出るので、保存しない User で同じ画面を出す
  def show_dummy_setup
    return if user_signed_in? || session[:rejected_bot_email].blank?

    @user = User.new(email: session[:rejected_bot_email])
    render :show
  end
end
