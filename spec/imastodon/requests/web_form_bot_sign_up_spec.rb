# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Web form bot sign-up (imastodon)', type: :request do
  let(:bot_username) { 'msface9cdb3fa5f0dc' }
  let(:bot_reason) { 'I would like to join this community and follow interesting people.' }

  before { Setting.registrations_mode = 'approved' }

  def sign_up(username:, reason:, email: 'bot@example.com')
    post '/auth', params: { user: { account_attributes: { username: username }, invite_request_attributes: { text: reason }, email: email, password: '12345678', password_confirmation: '12345678', agreement: '1' } }
  end

  describe 'POST /auth' do
    subject { sign_up(username: username, reason: reason) }

    context 'when the username is ms + 16 hex digits and the reason is the bot text' do
      let(:username) { bot_username }
      let(:reason) { bot_reason }

      it 'redirects to the setup page without creating an account or sending an e-mail' do
        emails = capture_emails do
          expect { subject }
            .to not_change(User, :count)
            .and not_change(Account, :count)
        end

        expect(emails).to be_empty
        expect(response).to redirect_to(auth_setup_path)
      end

      it 'shows the same setup page as a real sign-up' do
        subject
        get auth_setup_path

        expect(response).to have_http_status(200)
        expect(response.parsed_body.at('h1.title').text).to eq(I18n.t('auth.setup.title'))
        expect(response.parsed_body.at('p.lead strong').text).to eq('bot@example.com')
      end

      it 'logs the username and IP of the rejected bot' do
        allow(Rails.logger).to receive(:info)

        subject

        expect(Rails.logger)
          .to have_received(:info)
          .with("Rejected web form bot sign-up: username=#{bot_username} ip=127.0.0.1")
      end
    end

    context 'when only the username matches' do
      let(:username) { bot_username }
      let(:reason) { 'アイマスが好きです' }

      it 'creates an account with the bot-like username' do
        expect { subject }
          .to change(User, :count).by(1)

        expect(Account.find_local(bot_username)).to be_present
      end
    end

    context 'when only the reason matches' do
      let(:username) { 'fuyuko' }
      let(:reason) { bot_reason }

      it 'creates an account with the bot reason' do
        expect { subject }
          .to change(User, :count).by(1)

        expect(Account.find_local('fuyuko')).to be_present
      end
    end

    context 'when the hex part of the username is not 16 digits' do
      let(:username) { "#{bot_username}0" }
      let(:reason) { bot_reason }

      it 'creates an account with the 17-digit username' do
        expect { subject }
          .to change(User, :count).by(1)

        expect(Account.find_local("#{bot_username}0")).to be_present
      end
    end

    context 'when a real sign-up follows a rejected one in the same session' do
      it 'shows the setup page of the real user' do
        sign_up(username: bot_username, reason: bot_reason)
        sign_up(username: 'fuyuko', reason: 'アイマスが好きです', email: 'fuyuko@example.com')
        get auth_setup_path

        expect(response.parsed_body.at('p.lead strong').text).to eq('fuyuko@example.com')
      end
    end
  end
end
