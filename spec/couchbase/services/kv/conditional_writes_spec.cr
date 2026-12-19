require "../../../spec_helper"

private alias KV = CouchBase::Services::KV
private alias KVSpec = CouchBase::SpecHelpers::KVHelpers

describe "KV conditional writes" do
  it "uses one ADD, GET and CAS REPLACE with collection keys and the original key's vbucket" do
    cas = 0xfedcba9876543210_u64
    key = "User::seq_no"
    document = %({"name":"Ada"})
    server = KVSpec.start_server(7) do |socket, request|
      value = case request.opcode
              when KV::Opcode::Hello.value
                Bytes[0, 0x12]
              when KV::Opcode::GetCollectionsManifest.value
                %({"scopes":[{"name":"shop","collections":[{"name":"users","uid":"12c"}]}]}).to_slice
              when KV::Opcode::Get.value
                document.to_slice
              else
                Bytes.empty
              end
      KVSpec.encode_response(socket, request.opcode, KV::Status::Success.value, value: value, cas: cas)
    end
    client = KV::Client.new(server.endpoint, "user", "pass", "bucket", vbucket_count: 64_u16)
    users = client.scope("shop").collection("users")
    users.insert(key, document, expiry: 300_u32, json: true).should be_true
    users.get_with_cas(key).should eq({document.to_slice, cas})
    users.replace(key, Bytes[0, 255], cas: cas, expiry: 60_u32).should be_true

    4.times { server.requests.receive }
    add, get, replace = server.requests.receive, server.requests.receive, server.requests.receive
    {add, get, replace}.each do |request|
      request.key.to_slice.should eq(KV.collection_key(300_u32, key))
      request.vbucket.should eq(60_u16)
    end
    add.opcode.should eq(KV::Opcode::Add.value)
    add.cas.should eq(0_u64)
    add.extras.should eq(Bytes[2, 0, 0, 0, 0, 0, 1, 44])
    add.value.should eq(document.to_slice)
    get.opcode.should eq(KV::Opcode::Get.value)
    replace.opcode.should eq(KV::Opcode::Replace.value)
    replace.cas.should eq(cas)
    replace.extras.should eq(Bytes[0, 0, 0, 0, 0, 0, 0, 60])
    replace.value.should eq(Bytes[0, 255])
  ensure
    client.try(&.close)
    server.try(&.close)
  end

  it "distinguishes missing documents and conflicts from other errors" do
    statuses = [
      KV::Status::Success, KV::Status::Success, KV::Status::Success,
      KV::Status::KeyNotFound, KV::Status::KeyNotFound, KV::Status::KeyExists,
      KV::Status::KeyExists, KV::Status::KeyNotFound, KV::Status::AuthError,
      KV::Status::TempFailure, KV::Status::InvalidArgs,
    ]
    server = KVSpec.start_server(statuses.size) do |socket, request|
      KVSpec.encode_response(socket, request.opcode, statuses.shift.value)
    end
    client = KV::Client.new(server.endpoint, "user", "pass", "bucket")
    expect_raises(ArgumentError, /CAS/) { client.replace("key", "value", 0_u64) }
    client.get_with_cas("key").should be_nil
    expect_raises(KV::NotFound) { client.get("key") }
    client.insert("key", "value").should be_false
    client.replace("key", "value", 1_u64).should be_false
    client.replace("key", "value", 2_u64).should be_false
    expect_raises(KV::AuthFailed) { client.get_with_cas("key") }
    expect_raises(KV::Error, /TempFailure/) { client.insert("key", "value") }
    expect_raises(KV::Error, /InvalidArgs/) { client.replace("key", "value", 1_u64) }
  ensure
    client.try(&.close)
    server.try(&.close)
  end

  it "fails over without replaying a conditional write whose reply was lost" do
    first = KVSpec.start_server(4) do |socket, request|
      unless request.opcode == KV::Opcode::Add.value
        KVSpec.encode_response(socket, request.opcode, KV::Status::Success.value)
      end
    end
    second = KVSpec.start_server(4)
    cluster = KV::Cluster.new([first.endpoint, second.endpoint], "user", "pass", "bucket", size: 1)
    expect_raises(IO::Error) { cluster.insert("key", "value") }
    cluster.active_endpoint.should eq(second.endpoint)
    cluster.get_with_cas("key")
    3.times { second.requests.receive }
    second.requests.receive.opcode.should eq(KV::Opcode::Get.value)
  ensure
    cluster.try(&.close)
    first.try(&.close)
    second.try(&.close)
  end
end
