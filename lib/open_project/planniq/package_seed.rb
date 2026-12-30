# frozen_string_literal: true

require "net/http"
require "json"
require "stringio"
require "zlib"
require "rubygems/package"
require "digest"
require "base64"

module OpenProject
  module Planniq
    # Puts the packages of OpPackages in Forgejo's real registry for the demo: container images, Helm charts and
    # generic packages, published the way a pipeline would. A version that is there already stays. Needs Rails.
    class PackageSeed
      def initialize(owner, settings = Attributes.read)
        @owner = owner
        @url = settings["forgejo_url"].to_s.chomp("/")
        @token = settings["forgejo_token"].to_s
      end

      def publish(type, name, version)
        case type
        when "container" then container(name, version)
        when "helm" then helm(name, version)
        else generic(name, version)
        end
      end

      private

      def request(klass, path, body = nil, headers = {})
        uri = URI("#{@url}#{path}")
        req = klass.new(uri, { "Authorization" => "token #{@token}" }.merge(headers))
        req.body = body
        Net::HTTP.start(uri.host, uri.port, open_timeout: 5, read_timeout: 30) { |http| http.request(req) }
      end

      def generic(name, version)
        request(Net::HTTP::Put, "/api/packages/#{@owner}/generic/#{name}/#{version}/#{name}.txt", "#{name} #{version}\n").code
      end

      def helm(name, version)
        request(Net::HTTP::Post, "/api/packages/#{@owner}/helm/api/charts", chart(name, version), "Content-Type" => "application/gzip").code
      end

      def chart(name, version)
        yaml = "apiVersion: v2\nname: #{name}\nversion: #{version}\ndescription: Chart of #{name}\n"
        tar = StringIO.new
        Gem::Package::TarWriter.new(tar) { |writer| writer.add_file_simple("#{name}/Chart.yaml", 0o644, yaml.bytesize) { |io| io.write(yaml) } }
        gzip(tar.string)
      end

      def gzip(data)
        out = StringIO.new
        writer = Zlib::GzipWriter.new(out)
        writer.write(data)
        writer.close
        out.string
      end

      # An image of one empty layer, pushed over the registry API.
      def container(name, version)
        bearer = container_token
        layer = gzip(StringIO.new.tap { |tar| Gem::Package::TarWriter.new(tar) { |_| nil } }.string)
        config = { architecture: "amd64", os: "linux", rootfs: { type: "layers", diff_ids: [] } }.to_json
        manifest = { schemaVersion: 2, mediaType: "application/vnd.oci.image.manifest.v1+json",
                     config: blob(name, config, "application/vnd.oci.image.config.v1+json", bearer),
                     layers: [blob(name, layer, "application/vnd.oci.image.layer.v1.tar+gzip", bearer)] }.to_json
        request(Net::HTTP::Put, "/v2/#{@owner}/#{name}/manifests/#{version}", manifest,
                "Authorization" => "Bearer #{bearer}", "Content-Type" => "application/vnd.oci.image.manifest.v1+json").code
      end

      def blob(name, data, media, bearer)
        digest = "sha256:#{Digest::SHA256.hexdigest(data)}"
        request(Net::HTTP::Post, "/v2/#{@owner}/#{name}/blobs/uploads/?digest=#{digest}", data,
                "Authorization" => "Bearer #{bearer}", "Content-Type" => "application/octet-stream")
        { mediaType: media, digest:, size: data.bytesize }
      end

      def container_token
        login = JSON.parse(request(Net::HTTP::Get, "/api/v1/user").body)["login"]
        basic = Base64.strict_encode64("#{login}:#{@token}")
        JSON.parse(request(Net::HTTP::Get, "/v2/token?service=container_registry&scope=*", nil, "Authorization" => "Basic #{basic}").body)["token"]
      end
    end
  end
end
