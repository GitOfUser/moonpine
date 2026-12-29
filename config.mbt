///|
/// Pinecone API version pinned by this client. Bump together with the bundled
/// OpenAPI descriptors, never silently.
let api_version : String = "2026-10"

///|
/// Endpoints and credentials for one Pinecone project.
pub(all) struct ClientConfig {
  api_key : String
  control_host : String
  data_host : String
  max_retries : Int
}

///|
/// Build a config for a serverless index. `data_host` is the index-specific
/// host Pinecone reports through `describe_index`.
pub fn ClientConfig::new(api_key : String, data_host : String) -> ClientConfig {
  {
    api_key,
    control_host: "https://api.pinecone.io",
    data_host,
    max_retries: 3,
  }
}

///|
/// The `Api-Key`, `X-Pinecone-API-Version` and content headers every request
/// must carry. Kept as data so tests can assert on it without networking.
pub fn ClientConfig::headers(self : ClientConfig) -> Array[(String, String)] {
  [
    ("Api-Key", self.api_key),
    ("X-Pinecone-API-Version", api_version),
    ("Content-Type", "application/json"),
    ("Accept", "application/json"),
  ]
}

///|
/// Redacted header list, safe to log. The API key never leaves the process.
pub fn ClientConfig::redacted_headers(self : ClientConfig) -> Array[(String, String)] {
  self.headers().map(fn(pair) {
    if pair.0 == "Api-Key" {
      ("Api-Key", "***")
    } else {
      pair
    }
  })
}

///|
/// API version this build targets.
pub fn pinned_api_version() -> String {
  api_version
}