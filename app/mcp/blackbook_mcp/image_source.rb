# frozen_string_literal: true

require "ipaddr"
require "net/http"
require "resolv"

module BlackbookMcp
  # The file of a new image: data sent in the call, or what a public address gives.
  # An address is fetched only from public IPs, connecting to the IP that was checked, so that
  # neither a name nor a redirect reaches the server's own network.
  module ImageSource
    TYPES = {
      "image/jpeg" => "jpg", "image/png" => "png", "image/gif" => "gif", "image/webp" => "webp", "image/avif" => "avif"
    }.freeze
    MAX_BYTES = 25.megabytes
    REDIRECTS = 3
    SECONDS = 15

    # Besides those that IPAddr calls private, loopback or link-local.
    BLOCKED = %w[
      0.0.0.0/8 100.64.0.0/10 192.0.0.0/24 192.0.2.0/24 198.18.0.0/15 198.51.100.0/24 203.0.113.0/24
      224.0.0.0/4 240.0.0.0/4 ::/128 64:ff9b::/96 100::/64 2001:db8::/32 ff00::/8
    ].map { |range| IPAddr.new(range) }.freeze

    module_function

    def from_data(text)
      bytes = Base64.strict_decode64(text.to_s.sub(/\Adata:[^,]*,/, "").gsub(/\s/, ""))
      file(bytes)
    rescue ArgumentError
      raise Refused, "The data is not base64"
    end

    def from_url(text)
      file(fetch(parse(text), REDIRECTS))
    rescue Timeout::Error, SystemCallError, IOError, OpenSSL::SSL::SSLError, Net::HTTPBadResponse
      raise Refused, "The address could not be fetched"
    end

    # What Active Storage attaches, named by its type, since the image is renamed after its extension.
    def file(bytes)
      raise Refused, "The image is empty" if bytes.empty?
      raise Refused, "The image is larger than #{MAX_BYTES / 1.megabyte} MB" if bytes.bytesize > MAX_BYTES

      type = Marcel::MimeType.for(StringIO.new(bytes))
      extension = TYPES[type] || raise(Refused, "The file is not a JPEG, PNG, GIF, WebP or AVIF image")
      { io: StringIO.new(bytes), filename: "image.#{extension}", content_type: type }
    end

    def parse(text)
      uri = URI.parse(text.to_s.strip)
      raise Refused, "The address must be http or https" unless uri.is_a?(URI::HTTP) && uri.host.present?

      uri
    rescue URI::InvalidURIError
      raise Refused, "The address is not valid"
    end

    def fetch(uri, redirects)
      response, body = request(uri, public_address(uri.hostname))
      case response
      when Net::HTTPSuccess then body
      when Net::HTTPRedirection
        raise Refused, "The address redirects too often" if redirects.zero?

        fetch(parse(uri.merge(response["location"].to_s).to_s), redirects - 1)
      else raise Refused, "The address answered #{response.code}"
      end
    end

    # The response, and its body if it succeeded, read no further than the limit.
    def request(uri, address)
      http = Net::HTTP.new(uri.hostname, uri.port)
      http.ipaddr = address
      http.use_ssl = uri.scheme == "https"
      http.open_timeout = http.read_timeout = http.ssl_timeout = SECONDS
      http.start do
        http.request_get(uri.request_uri) do |response|
          return [response, nil] unless response.is_a?(Net::HTTPSuccess)

          return [response, read(response)]
        end
      end
    end

    def read(response)
      raise Refused, "The image is larger than #{MAX_BYTES / 1.megabyte} MB" if response.content_length.to_i > MAX_BYTES

      body = +"".b
      response.read_body do |chunk|
        body << chunk
        raise Refused, "The image is larger than #{MAX_BYTES / 1.megabyte} MB" if body.bytesize > MAX_BYTES
      end
      body
    end

    # The first address of the host, if every address it has is public.
    def public_address(host)
      addresses = Resolv.getaddresses(host.delete_prefix("[").delete_suffix("]"))
      raise Refused, "The address's host was not found" if addresses.empty?
      raise Refused, "The address is not public" unless addresses.all? { |address| public?(address) }

      addresses.first
    end

    def public?(text)
      address = IPAddr.new(text).native
      return false if address.private? || address.loopback? || address.link_local?

      BLOCKED.none? { |range| range.include?(address) }
    rescue IPAddr::InvalidAddressError
      false
    end
  end
end
