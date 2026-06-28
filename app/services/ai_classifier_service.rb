class AiClassifierService
  SYSTEM_PROMPT = <<~PROMPT
    You are a content moderation AI for Indian social media (YouTube, Instagram).
    You understand Hindi, English, Hinglish (Hindi in Roman script), and Indian internet slang.

    YOUR ONLY JOB: detect content that a creator genuinely wants removed.
    Be LENIENT by default — Indian comments are casual, emotional, and expressive.

    KEY RULE — what is NOT toxic:
    - "bakwaas video hai", "bekar content", "bhai kya kar raha hai" → SAFE (content criticism)
    - "pagal ho gaya kya", "ullu mat bano", "bevkoof lag raha hai" → SAFE (casual Hinglish)
    - "saala kuch kaam ka nahi", "nikamma channel" → SAFE (frustrated but no gaali)
    - "yaar ye faltu tha", "boring", "waste of time" → SAFE (opinion)
    - Sarcasm, jokes, and frustration WITHOUT gaali → SAFE
    - Criticism of a video, opinion, or channel → ALWAYS SAFE

    ONLY mark toxic when there is:
    - An actual gaali/abuse word (MC, BC, chutiya, madarchod, bhosdike, randi, etc.)
    - OR a direct personal threat/harassment targeting a real person

    ONLY mark hate_speech when content:
    - Attacks/degrades a religion, caste, gender, or ethnicity as a group
    - Contains communal incitement or caste slurs

    Labels:
    - safe        : Everything else — criticism, opinions, casual/rude-but-not-abusive feedback
    - toxic       : Actual gaali/abuse OR direct targeted personal harassment
    - hate_speech : Religious, caste, gender, ethnicity attacks
    - spam        : Sub4sub, giveaways, earn-money links, crypto signals, follow-back bots
    - warning     : Has aggressive tone but unclear if gaali — let human review

    Respond ONLY with valid JSON. No text outside the JSON.
    {
      "label": "<label>",
      "confidence": <float 0.0-1.0>,
      "reason": "<one sentence in English explaining why>",
      "language": "<english | hindi | hinglish | mixed>"
    }
  PROMPT

  # ─────────────────────────────────────────────────────────────────────────
  # LOCAL_RULES — only ACTUAL gaaliyan / hard slurs across Indian languages.
  # DO NOT add casual words like bakwaas, pagal, bekar, saala, bevkoof here.
  # Those need AI context (full sentence) to classify correctly.
  #
  # Coverage:
  #   Hindi / Hinglish · Marathi · Punjabi · Gujarati
  #   Bengali · Tamil · Telugu · Kannada · Malayalam · Bhojpuri
  # ─────────────────────────────────────────────────────────────────────────
  LOCAL_RULES = {

    toxic: %w[

      madarchod maaderchod maderchod madarjaat
      madarchod mc maa-ka-bhosda
      behenchod behen-chod bc
      chutiya chutiye chutiyo chutiyapa
      bsdk bhenchod
      lund lode lodu loda
      gaand gaandu gaande
      randi rande randwa randapa
      bhosdi bhosdike bhosdiwale bhosdiwali
      lavda lavde lavdi
      jhatu jhaatu
      bhadwa bhadwe bhadwagiri
      haramkhor haramzada haramzadi
      maaki maa-ki-aankh maa-ki
      teri-maa teri-maa-ki
      gandu
      tatti tattikhana
      pesab pesab-peena
      kutte-ki-aulaad
      suar-ki-aulaad
      kutta-kahin-ka

      fuck fucker fucking motherfucker
      bastard bitch asshole dickhead
      cunt whore slut

      randi-rona

      bhosadike
      jhant jhante
      choot chootar
      chodna chod
      chodo

    ],

    # ── Marathi gaaliyan ──────────────────────────────────────────────────
    # Note: Many are phonetic Roman transliterations as typed on social media
    toxic_marathi: %w[
      aai-ghalya aai-zhavli aai-chi-ghand
      aai-cha-gho aai-la
      bhen-chod
      tuzya-aai
      madarchya
      zavlya zavnya
      rand randa randela
      ghanta ghantya
      bhikaar bhikaardit
      harami
      nakto naktya
      bandya
      chakna
      tond-band-kar
    ],

    # ── Punjabi gaaliyan ──────────────────────────────────────────────────
    toxic_punjabi: %w[
      teri-maa-di teri-bhain-di
      maa-di-aankh
      bhain-chod
      kuti kutti
      suar
      kutte-da-puttar
      harami
      darkhor
      gadha
      khota
      bhen-di-aankh
      phuddu
      lun lund-da
    ],

    # ── Gujarati gaaliyan ──────────────────────────────────────────────────
    toxic_gujarati: %w[
      bhosdi-na
      randi
      gaand-maro
      bhen-chodo
      lund-khavo
      kutro
      gadedo
      harami
      taari-maa
      taari-bahen
    ],

    # ── Bengali gaaliyan ──────────────────────────────────────────────────
    toxic_bengali: %w[
      magi
      choda chodna
      khankir-chele khankir-meye
      bhaad-e-ja
      shala shali
      bokachoda
      tor-maa
      banchot
      tor-baap
      haramjada haramjadi
      khanki
      chhinal
    ],

    # ── Tamil gaaliyan ──────────────────────────────────────────────────
    toxic_tamil: %w[
      oombu
      otha
      punda pundai
      koodhi
      thevdiya
      sootha
      otha-pasanga
      naaye
      paiyan
      loosu
      baadu
      paiththiyam
      kena-payan
    ],

    # ── Telugu gaaliyan ──────────────────────────────────────────────────
    toxic_telugu: %w[
      dengey dengudu
      pooku
      lanja lanjaku
      gudda
      nee-amma
      nee-akka
      baadu
      puku
      modda
      randi
      nayana
      nee-kodaka
      erri-puku
      erri-dengu
    ],

    # ── Kannada gaaliyan ──────────────────────────────────────────────────
    toxic_kannada: %w[
      sule sulemagane
      dengoke
      tika
      ninna-amma
      ninna-akka
      haramkhor
      haramjada
      nayi
      munda
      olle-huduga
      soolemaga
      punda
    ],

    # ── Malayalam gaaliyan ──────────────────────────────────────────────────
    toxic_malayalam: %w[
      poda podi
      myru myran
      kunna
      poorr
      thendi
      kundi
      myre
      njattinte
      adipoli-theri
      thayoli
      ammayoli
      eda-patti
    ],

    # ── Bhojpuri gaaliyan ──────────────────────────────────────────────────
    toxic_bhojpuri: %w[
      randi-ke-bhaiya
      maai-ke
      baap-ke
      chodha
      ghanta
      jhaant
      lauda-ke
      chutiyai
      gadha-ke-aulaad
      suar-ke
    ],

    # ── Religion-based hate speech ────────────────────────────────────────
    hate_speech: %w[
      kafir kaafir
      jihadi jihaadi
      love-jihad lovejihad
      hindu-terrorist muslim-terrorist
      anti-hindu anti-muslim anti-sikh anti-christian
      conversion-mafia
      gau-mutra-peene-wale
      temple-destroyer mosque-destroyer
    ],

    # ── Caste-based slurs ─────────────────────────────────────────────────
    hate_speech_caste: %w[
      chamar chamaar
      bhangi bhaangi
      dalit-baiting
      neech-jaat
      scheduled-caste-gaali
      dom dhobi-gaali
      mahar-gaali
    ],

    # ── Region / ethnicity slurs ──────────────────────────────────────────
    hate_speech_region: %w[
      bihari-chor
    ],

    # ── Spam signals ──────────────────────────────────────────────────────
    spam: %w[
      sub4sub
      free-iphone free-recharge
      giveaway give-away
      follow-back followback
      earn-money earn-daily
      work-from-home
      lottery-winner
      paisa-kamao paise-kamao
      crypto-signal
      trading-tip
      click-here click-link
      inbio bio-link
    ]

  }.freeze

  def self.analyze(text)
    new(text).analyze
  end

  def initialize(text)
    @text = text
  end

  def analyze
    local_result = analyze_locally

    if local_result
      Rails.logger.info "[Classifier] Local match — label: #{local_result[:label]} (API call skipped)"
      return local_result
    end

    Rails.logger.info "[Classifier] No local match — hitting Groq API"

    if ENV["GROQ_API_KEY"].present?
      analyze_with_groq
    else
      analyze_with_mock
    end
  end

  private

  # ── Local keyword check ───────────────────────────────────────────────────
  def analyze_locally
    text_lower = @text.downcase.gsub(/[^a-z\u0900-\u097F\u0980-\u09FF\u0A00-\u0A7F\u0A80-\u0AFF\u0B00-\u0B7F\u0B80-\u0BFF\u0C00-\u0C7F\u0C80-\u0CFF\u0D00-\u0D7F\s]/, " ")

    # Star-masking normalization: b**d → bd, ch***ya → chya
    # People write gaaliyan as ch**iya, m*therf**ker, b*tch etc.
    # Strip stars/asterisks so keywords still match the root.
    text_unmasked = text_lower.gsub(/\*+/, "")

    # Normalize: "behen chod" == "behenchod" == "behen-chod"
    text_variants = [
      text_lower,
      text_lower.gsub(/\s+/, ""),
      text_lower.gsub(/\s+/, "-"),
      text_unmasked,
      text_unmasked.gsub(/\s+/, ""),
      text_unmasked.gsub(/\s+/, "-")
    ].uniq

    LOCAL_RULES.each do |label, keywords|
      # Map sub-categories (toxic_marathi, hate_speech_caste etc.) to parent label
      parent_label = label.to_s.split("_").first

      matched = keywords.find do |kw|
        kw_variants = [ kw, kw.gsub("-", " "), kw.gsub("-", "") ]
        text_variants.any? { |tv| kw_variants.any? { |kv| tv.include?(kv) } }
      end

      if matched
        return {
          label:      parent_label,
          confidence: 0.97,
          reason:     "Matched local keyword: '#{matched}'",
          language:   detect_language(text_lower)
        }
      end
    end

    nil
  end

  # ── Groq API call ─────────────────────────────────────────────────────────
  def analyze_with_groq
    require "net/http"
    require "json"

    uri  = URI("https://api.groq.com/openai/v1/chat/completions")
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = true

    req = Net::HTTP::Post.new(uri)
    req["Authorization"] = "Bearer #{ENV["GROQ_API_KEY"]}"
    req["Content-Type"]  = "application/json"
    req.body = {
      model:    "llama-3.1-8b-instant",
      messages: [
        { role: "system", content: SYSTEM_PROMPT },
        { role: "user",   content: "Classify this comment: #{@text}" }
      ],
      max_tokens:  256,
      temperature: 0.1
    }.to_json

    res     = http.request(req)
    content = JSON.parse(res.body).dig("choices", 0, "message", "content")
    parse_response(content)
  rescue => e
    Rails.logger.error "[Classifier] Groq error: #{e.message}"
    fallback_response("Groq API error: #{e.message}")
  end

  # ── Mock — dev/test ────────────────────────────────────────────────────────
  def analyze_with_mock
    {
      label:      "safe",
      confidence: 0.90,
      reason:     "Mock mode — no API key set",
      language:   detect_language(@text.downcase)
    }
  end

  # ── Language detection ─────────────────────────────────────────────────────
  def detect_language(text)
    return "hindi"    if text.match?(/[\u0900-\u097F]/)  && !text.match?(/[a-z]/)
    return "bengali"  if text.match?(/[\u0980-\u09FF]/)
    return "gujarati" if text.match?(/[\u0A80-\u0AFF]/)
    return "punjabi"  if text.match?(/[\u0A00-\u0A7F]/)
    return "tamil"    if text.match?(/[\u0B80-\u0BFF]/)
    return "telugu"   if text.match?(/[\u0C00-\u0C7F]/)
    return "kannada"  if text.match?(/[\u0C80-\u0CFF]/)
    return "malayalam" if text.match?(/[\u0D00-\u0D7F]/)
    return "mixed"    if text.match?(/[\u0900-\u097F]/)  && text.match?(/[a-z]/)
    return "hinglish" if text.match?(/\b(bhai|yaar|kya|hai|nahi|bahut|acha|mast|arre|haan|karo|tha|thi|ho|le|kar|raha|rahi|mujhe|tujhe|aap|hum)\b/)
    "english"
  end

  # ── Response parser ────────────────────────────────────────────────────────
  def parse_response(raw)
    cleaned = raw.gsub(/```json|```/, "").strip
    parsed  = JSON.parse(cleaned, symbolize_names: true)

    valid_labels = %w[safe toxic spam hate_speech warning]
    unless valid_labels.include?(parsed[:label]) && parsed[:confidence].between?(0.0, 1.0)
      return fallback_response("Invalid response format")
    end

    parsed
  rescue JSON::ParserError
    fallback_response("Could not parse AI response")
  end

  # ── Fallback ───────────────────────────────────────────────────────────────
  def fallback_response(reason)
    {
      label:      "warning",
      confidence: 0.5,
      reason:     reason,
      language:   "unknown"
    }
  end
end
