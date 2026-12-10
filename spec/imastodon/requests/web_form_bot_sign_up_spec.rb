# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Web form bot sign-up (imastodon)', type: :request do
  describe 'POST /auth' do
    context 'when the username is ms + 16 hex digits and the reason is the bot text' do
      it 'redirects to the setup page without creating an account or sending an e-mail'

      it 'shows the same setup page as a real sign-up'

      it 'logs the username and IP of the rejected bot'
    end

    context 'when only the username matches' do
      it 'creates an account with the bot-like username'
    end

    context 'when only the reason matches' do
      it 'creates an account with the bot reason'
    end

    context 'when the hex part of the username is not 16 digits' do
      it 'creates an account with the 17-digit username'
    end

    context 'when a real sign-up follows a rejected one in the same session' do
      it 'shows the setup page of the real user'
    end
  end
end
