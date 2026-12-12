# frozen_string_literal: true

module DeliveredMailLink
  private

  # テストメールのHTMLパートから、指定したリンクのURIを取り出す。
  def delivered_mail_link(mail, label)
    html = Nokogiri::HTML(mail.html_part.decoded)
    link = html.css("a[href]").find { |anchor| anchor.text == label }
    expect(link).to be_present
    URI.parse(link["href"])
  end
end

RSpec.configure do |config|
  config.include DeliveredMailLink, type: :request
  config.include DeliveredMailLink, type: :system
end
