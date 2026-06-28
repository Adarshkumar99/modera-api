# Processes incoming Telegram updates (messages, commands, group messages)
# Docs: https://github.com/telegram-bot-sdk/telegram-bot-ruby
# Docs: https://core.telegram.org/bots/api
class TelegramHandlerService
  def initialize(update)
    @update  = update
    @message = update[:message]                                    # The actual message object
    @bot     = Telegram::Bot::Client.new(ENV["TELEGRAM_BOT_TOKEN"]) # Authenticated bot instance
  end

  def handle
    # Ignore updates that have no message (e.g. edited messages, reactions)
    return unless @message

    text      = @message[:text].to_s.strip                  # Message text, safe default to ""
    chat_id   = @message.dig(:chat, :id)                    # Where to send the reply
    from      = @message[:from] || {}                       # Sender info (id, username, first_name)
    chat_type = @message.dig(:chat, :type).to_s             # "private", "group", "supergroup"

    case text
    when "/start"
      handle_start(chat_id)                                 # Show welcome message

    when "/help"
      handle_help(chat_id)                                  # Show available commands

    when /\A\/analyze (.+)\z/m                              # /analyze <any text, multiline>
      handle_analyze(chat_id, $1.strip)                     # $1 = captured comment text

    when /\A\/connect (.+)\z/                               # /connect <jwt_token>
      handle_connect(chat_id, from[:id], $1.strip)          # Link ModeraAI account via JWT

    else
      # Non-command message in a group — check for toxicity
      if chat_type.in?([ "group", "supergroup" ])
        handle_group_message(chat_id, text, @message[:message_id], from)
      end
      # Private non-command messages are ignored
    end
  end

  private

  # Send welcome message with available commands
  def handle_start(chat_id)
    send_message(chat_id, <<~MSG)
      👋 *Welcome to ModeraAI Bot!*

      I help Indian creators moderate comments using AI.
      I understand Hindi, English, and Hinglish 🇮🇳

      *Commands:*
      /analyze <comment> — Analyze a single comment
      /connect <token>   — Connect your ModeraAI account
      /help              — Show this message

      *For groups:*
      Add me as admin → I'll auto-delete toxic comments!
    MSG
  end

  # Send help message with command reference (Hinglish for Indian users)
  def handle_help(chat_id)
    send_message(chat_id, <<~MSG)
      *ModeraAI Bot Commands:*

      /analyze <text> — AI se comment classify karo
      /connect <token> — ModeraAI account se link karo

      *Auto-moderation (groups):*
      1. Mujhe group mein add karo
      2. Admin rights do (delete messages)
      3. Main toxic comments auto-delete karunga ✅
    MSG
  end

  # Run AI analysis on a comment and show result with emoji + confidence
  def handle_analyze(chat_id, text)
    send_message(chat_id, "⏳ Analyzing...")

    result = AiClassifierService.analyze(text)

    # Map AI label to a visual emoji for quick understanding
    label_emoji = {
      "safe"        => "✅",
      "toxic"       => "🔴",
      "spam"        => "🟡",
      "hate_speech" => "⛔",
      "warning"     => "⚠️"
    }[result[:label]] || "❓" # Fallback if unknown label

    send_message(chat_id, <<~MSG)
      #{label_emoji} *#{result[:label].upcase}*
      📊 Confidence: #{(result[:confidence] * 100).round}%
      🌐 Language: #{result[:language]}
      💬 Reason: #{result[:reason]}
    MSG
  end

  # Link a Telegram user to their ModeraAI account using a JWT token
  def handle_connect(chat_id, telegram_user_id, jwt_token)
    # Decode JWT — returns the authenticated User directly (raises
    # InvalidToken/ExpiredToken if bad). NOTE: decode() returns a User
    # object, not a payload hash — don't call payload["user_id"] on it.
    user = JsonWebToken.decode(jwt_token)

    # Save Telegram chat ID so we can message this user later
    user.update!(telegram_chat_id: telegram_user_id.to_s)

    send_message(chat_id, <<~MSG)
      ✅ *Connected successfully!*
      Your ModeraAI account is now linked.
      Add me to your Telegram group as admin for auto-moderation!
    MSG
  rescue => e
    # Don't expose error details — just tell user the token is invalid
    send_message(chat_id, "❌ Invalid token. Copy your token from ModeraAI dashboard.")
  end

  # Auto-moderate group messages — delete if toxic or hate speech
  def handle_group_message(chat_id, text, message_id, from)
    return if text.blank?          # Ignore empty messages
    return if text.start_with?("/") # Ignore commands (handled separately above)

    result = AiClassifierService.analyze(text)

    if result[:label].in?([ "toxic", "hate_speech" ])
      begin
        # Delete the toxic message from the group
        @bot.api.delete_message(chat_id: chat_id, message_id: message_id)

        # Notify group with reason (use username or first_name as fallback)
        send_message(chat_id, <<~MSG)
          ⚠️ @#{from[:username] || from[:first_name]} ka message remove kiya gaya.
          Reason: #{result[:label].humanize} (#{(result[:confidence] * 100).round}% confidence)
        MSG
      rescue => e
        # Bot may lack admin rights — log but don't crash
        Rails.logger.error "Telegram delete error: #{e.message}"
      end
    end
    # Safe messages are ignored — no action needed
  end

  # Send a Markdown-formatted message to a Telegram chat
  def send_message(chat_id, text)
    @bot.api.send_message(
      chat_id:    chat_id,
      text:       text,
      parse_mode: "Markdown" # Enables *bold*, _italic_ formatting in messages
    )
  rescue => e
    # Log but don't raise — a failed message shouldn't crash the whole handler
    Rails.logger.error "Telegram send error: #{e.message}"
  end
end

# ─── Full Request Flow ────────────────────────────────────────────────
#
# Telegram webhook (Controller)
#     │
#     └── TelegramHandlerService.new(params)
#             │
#             └── initialize
#                     │  @message = incoming message object
#                     │  @bot     = authenticated Telegram client
#                     │
#                     └── handle
#                             │
#                             ├── /start      → handle_start       (welcome message)
#                             ├── /help       → handle_help        (command list)
#                             ├── /analyze    → handle_analyze     → AiClassifierService
#                             ├── /connect    → handle_connect     → JsonWebToken.decode → User.update!
#                             └── group msg   → handle_group_message → AiClassifierService
#                                                                           │
#                                                                     toxic? → delete_message
#                                                                           │
#                                                                     notify group
