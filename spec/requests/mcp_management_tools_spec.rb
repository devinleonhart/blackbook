# frozen_string_literal: true

require "rails_helper"

RSpec.describe "MCP universe, collaborator and image tools", type: :request do
  include_context "with MCP"

  let(:jpeg) { file_fixture("test_image.jpg").binread }
  let(:friend) { create(:user) }

  def write(name, arguments)
    tool_data(name, arguments, token: writer)
  end

  describe "universes" do
    it "are created by an admin, who owns them" do
      expect(tool_error("create_universe", { name: "Mine" }, token: writer))
        .to eq("Only an admin may create a universe")

      user.update!(admin: true)
      result = write("create_universe", { name: "Mine" })

      expect(Universe.find(result["id"])).to have_attributes(name: "Mine", owner: user)
      expect(result).to include("role" => "owner", "characters" => 0, "images" => 0)
      expect(tool_error("create_universe", { name: "Mine" }, token: writer)).to include("Name has already been taken")
    end

    it "are renamed by those who can see them only" do
      expect(write("update_universe", { id: universe.id, name: "Renamed" })).to include("name" => "Renamed")
      expect(tool_error("update_universe", { id: foreign_universe.id, name: "Mine" }, token: writer))
        .to eq("Universe not found")
      expect(foreign_universe.reload.name).not_to eq("Mine")
    end
  end

  describe "collaborators" do
    it "are added, listed and removed by the owner" do
      result = write("add_collaborator", { universe_id: universe.id, email: " #{friend.email.upcase} " })

      expect(result).to eq([{ "display_name" => friend.display_name, "email" => friend.email }])
      expect(tool_data("list_collaborators", { universe_id: universe.id }, token: reader)).to eq(result)
      expect(tool_data("remove_collaborator", { universe_id: universe.id, email: friend.email }, token: token))
        .to eq([])
      expect(universe.collaborators).to be_empty
    end

    it "are refused to collaborators, strangers, readers and writers without delete" do
      create(:collaboration, universe: foreign_universe, user: user)
      expect(tool_error("add_collaborator", { universe_id: foreign_universe.id, email: friend.email }, token: writer))
        .to eq("Only the universe's owner may manage its collaborators")
      expect(tool_error("add_collaborator", { universe_id: create(:universe).id, email: friend.email }, token: writer))
        .to eq("Universe not found")
      expect(tool_error("add_collaborator", { universe_id: universe.id, email: friend.email }, token: reader))
        .to be_present
      expect(tool_names(writer)).not_to include("remove_collaborator")
      expect(foreign_universe.collaborators).to eq([user])
    end

    it "give clear messages" do
      expect(tool_error("add_collaborator", { universe_id: universe.id, email: "nobody@example.com" }, token: writer))
        .to eq("No user has that email")
      expect(tool_error("add_collaborator", { universe_id: universe.id, email: user.email }, token: writer))
        .to include("cannot collaborate on their own universe")
      expect(tool_error("remove_collaborator", { universe_id: universe.id, email: friend.email }, token: token))
        .to eq("That user does not collaborate on the universe")
    end
  end

  describe "add_image" do
    let!(:aria) { create(:character, universe: universe, name: "Aria") }

    it "adds base64 data, tagged" do
      result = write("add_image", { universe_id: universe.id, data: Base64.strict_encode64(jpeg),
                                    character_ids: [aria.id] })
      image = Image.find(result["id"])

      expect(image.image_file.download).to eq(jpeg)
      expect(image.image_file.filename.to_s).to match(/\A\h{8}-.*\.jpg\z/)
      expect(result).to include("content_type" => "image/jpeg", "characters" => [{ "id" => aria.id, "name" => "Aria" }])
    end

    it "adds what a public address gives, following redirects" do
      responses = [Net::HTTPFound.new("1.1", "302", "Found").tap { |r| r["location"] = "/b.jpg" },
                   Net::HTTPOK.new("1.1", "200", "OK")]
      allow(BlackbookMcp::ImageSource).to receive(:public_address).and_return("93.184.216.34")
      allow(BlackbookMcp::ImageSource).to receive(:request) do |uri, _address|
        response = responses.shift
        [response, (jpeg if response.is_a?(Net::HTTPSuccess))].tap { expect(uri.host).to eq("example.com") }
      end

      result = write("add_image", { universe_id: universe.id, url: "https://example.com/a" })

      expect(Image.find(result["id"]).image_file.download).to eq(jpeg)
    end

    it "fetches no address that is not public" do
      allow(BlackbookMcp::ImageSource).to receive(:request)
      %w[http://127.0.0.1/a http://localhost/a http://10.50.50.2/a http://100.73.126.4/a http://169.254.169.254/a
         http://[::1]/a http://[fd7a:115c:a1e0::1]/a http://[::ffff:127.0.0.1]/a http://0.0.0.0/a].each do |url|
        expect(tool_error("add_image", { universe_id: universe.id, url: url }, token: writer))
          .to eq("The address is not public"), url
      end
      expect(tool_error("add_image", { universe_id: universe.id, url: "file:///etc/passwd" }, token: writer))
        .to eq("The address must be http or https")
      expect(BlackbookMcp::ImageSource).not_to have_received(:request)
    end

    it "checks each redirect" do
      allow(BlackbookMcp::ImageSource).to receive(:public_address).and_call_original
      allow(BlackbookMcp::ImageSource).to receive(:public_address).with("example.com").and_return("93.184.216.34")
      redirect = Net::HTTPFound.new("1.1", "302", "Found").tap { |r| r["location"] = "http://127.0.0.1/" }
      allow(BlackbookMcp::ImageSource).to receive(:request).once.and_return([redirect, nil])

      expect(tool_error("add_image", { universe_id: universe.id, url: "https://example.com/a" }, token: writer))
        .to eq("The address is not public")
    end

    it "refuses what is not an image, both sources, foreign characters and readers" do
      before = Image.count
      { { data: Base64.strict_encode64("<svg xmlns='http://www.w3.org/2000/svg'/>") } =>
          "The file is not a JPEG, PNG, GIF, WebP or AVIF image",
        { data: "not base64!" } => "The data is not base64",
        { data: "", url: "https://example.com/" } => "Give either data or url",
        {} => "Give either data or url",
        { data: Base64.strict_encode64(jpeg), character_ids: [create(:character).id] } => "Character not found" }
        .each do |arguments, message|
        expect(tool_error("add_image", arguments.merge(universe_id: universe.id), token: writer)).to eq(message)
      end
      expect(tool_error("add_image", { universe_id: foreign_universe.id, data: Base64.strict_encode64(jpeg) },
                        token: writer)).to eq("Universe not found")
      expect(tool_error("add_image", { universe_id: universe.id, data: Base64.strict_encode64(jpeg) }, token: reader))
        .to be_present
      expect(Image.count).to eq(before)
    end
  end
end
