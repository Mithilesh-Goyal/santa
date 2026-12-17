module ApplicationHelper
  STATUS_LABELS = { pending: "Pending", opened: "Opened link", viewed: "Viewed" }.freeze

  def participant_status_badge(participant)
    status = participant.status
    tag.span(STATUS_LABELS.fetch(status), class: "badge rounded-pill badge-status-#{status}")
  end

  def event_status_badge(event)
    if event.assigned?
      tag.span("Assigned", class: "badge rounded-pill text-bg-success")
    else
      tag.span("Draft", class: "badge rounded-pill text-bg-secondary")
    end
  end

  def invitation_link(participant)
    token = participant.invitation_token
    token.present? ? invitation_url(token: token) : nil
  end

  def invitation_message(participant, event)
    "🎅 Hi #{participant.name}! You're in the \"#{event.name}\" Secret Santa. Open your personal link to find out who you're gifting (keep it private): #{invitation_link(participant)}"
  end

  def whatsapp_share_url(text)
    "https://wa.me/?text=#{ERB::Util.url_encode(text)}"
  end

  def flash_class(type)
    { "notice" => "success", "alert" => "danger" }.fetch(type.to_s, "info")
  end
end
