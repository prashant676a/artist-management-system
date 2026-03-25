require "securerandom"
require "cgi"

# General utility functions available application-wide
module Helpers
  # Short for "HTML Escape".
  # Important security feature: Use `h(variable)` instead of `variable` in ERB files
  # whenever printing user-supplied text to prevent malicious scripts from running.
  def self.h(text)
    CGI.escapeHTML(text.to_s)
  end

  # Generates a random cryptographic token used to verify forms came from our website.
  def self.generate_csrf_token
    SecureRandom.hex(32)
  end

  # Provides the visual HTML representation for pages numbers: [< Prev]  [1] [2] [3]  [Next >]
  def self.pagination_html(current_page, total_pages, base_url)
    return "" if total_pages <= 1

    html = '<div class="pagination">'
    if current_page > 1
      html += %(<a href="#{base_url}?page=#{current_page - 1}" class="btn btn-sm">&laquo; Prev</a> )
    end

    (1..total_pages).each do |p|
      if p == current_page
        html += %(<span class="btn btn-sm btn-active">#{p}</span> )
      else
        html += %(<a href="#{base_url}?page=#{p}" class="btn btn-sm">#{p}</a> )
      end
    end

    if current_page < total_pages
      html += %(<a href="#{base_url}?page=#{current_page + 1}" class="btn btn-sm">Next &raquo;</a>)
    end

    html += "</div>"
    html
  end
end
