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

    redirect_to auth_setup_path
  end
end
