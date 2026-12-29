///|
/// Everything MoonPine can fail with at its own boundary.
pub suberror ApiError {
  Transport(String)
  Http(Int32, String)
  Decode(String)
  DimensionMismatch(Int32, Int32)
  NotFound(String)
  Unsupported(String)
}

///|
/// Human readable rendering used by the CLI and by the error tests.
pub fn ApiError::message(self : ApiError) -> String {
  match self {
    Transport(detail) => "transport: " + detail
    Http(status, detail) => "http " + status.to_string() + ": " + detail
    Decode(detail) => "decode: " + detail
    DimensionMismatch(expected, got) =>
      "dimension mismatch: expected " + expected.to_string() + ", got " + got.to_string()
    NotFound(id) => "not found: " + id
    Unsupported(detail) => "unsupported: " + detail
  }
}

///|
/// Validate that a vector matches the index dimension. Pinecone rejects the
/// whole request, so MoonPine fails before any network call is made.
pub fn ensure_dimension(expected : Int32, got : Int32) -> Unit raise ApiError {
  if expected != got {
    raise DimensionMismatch(expected, got)
  }
}
