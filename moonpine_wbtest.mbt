///|
fn upsert_code(index : Index, vectors : Array[Vector]) -> Int32 {
  index.upsert(None, vectors) catch {
    DimensionMismatch(_, _) => -1
    _ => -2
  }
}

///|
test "cosine ranks the parallel vector above the orthogonal one" {
  let index = Index::new("demo", 3, Cosine)
  let written = index.upsert(None, [
    Vector::new("a", [1.0, 0.0, 0.0]),
    Vector::new("b", [0.0, 1.0, 0.0]),
  ]) catch {
    _ => fail("upsert should not fail on a matching dimension")
  }
  assert_true(written == 2)
  let result = index.query(None, [1.0, 0.0, 0.0], 2) catch {
    _ => fail("query should not fail on a matching dimension")
  }
  assert_true(result.ns_name == default_namespace)
  assert_true(result.matches.length() == 2)
  assert_true(result.matches[0].id == "a")
  assert_true(result.matches[1].id == "b")
}

///|
test "euclidean prefers the nearest record" {
  let index = Index::new("demo", 2, Euclidean)
  let _ = index.upsert(None, [
    Vector::new("near", [1.0, 0.0]),
    Vector::new("far", [9.0, 0.0]),
  ]) catch {
    _ => fail("upsert should not fail")
  }
  let result = index.query(None, [1.0, 0.0], 2) catch {
    _ => fail("query should not fail")
  }
  assert_true(result.matches[0].id == "near")
  assert_true(result.matches[0].score > result.matches[1].score)
}

///|
test "upsert overwrites an existing id instead of duplicating it" {
  let index = Index::new("demo", 2, Cosine)
  assert_true(upsert_code(index, [Vector::new("a", [1.0, 0.0])]) == 1)
  assert_true(upsert_code(index, [Vector::new("a", [0.0, 1.0])]) == 1)
  assert_true(index.count(None) == 1)
  match index.fetch(None, "a") {
    Some(vector) => assert_true(vector.values[1] == 1.0)
    None => fail("the record disappeared after upsert")
  }
}

///|
test "a wrong dimension is rejected before anything is written" {
  let index = Index::new("demo", 2, Cosine)
  assert_true(upsert_code(index, [Vector::new("a", [1.0, 2.0, 3.0])]) == -1)
  assert_true(index.count(None) == 0)
}

///|
test "delete is idempotent" {
  let index = Index::new("demo", 1, DotProduct)
  assert_true(upsert_code(index, [Vector::new("a", [2.0])]) == 1)
  assert_true(index.delete(None, "a"))
  assert_false(index.delete(None, "a"))
  assert_true(index.count(None) == 0)
}

///|
test "list_ids is sorted and namespaces stay isolated" {
  let index = Index::new("demo", 1, Cosine)
  let written = index.upsert(None, [
    Vector::new("c", [1.0]),
    Vector::new("a", [1.0]),
    Vector::new("b", [1.0]),
  ]) catch {
    _ => fail("upsert should not fail")
  }
  assert_true(written == 3)
  let ids = index.list_ids(None)
  assert_true(ids.length() == 3)
  assert_true(ids[0] == "a")
  assert_true(ids[2] == "c")
  let other = index.upsert(Some("docs"), [Vector::new("z", [1.0])]) catch {
    _ => fail("upsert into another namespace should not fail")
  }
  assert_true(other == 1)
  assert_true(index.count(None) == 3)
  assert_true(index.count(Some("docs")) == 1)
  let names = index.space_names()
  assert_true(names.length() == 2)
  assert_true(names[0] == "docs")
}

///|
test "a zero vector scores 0 instead of dividing by zero" {
  let index = Index::new("demo", 2, Cosine)
  let _ = index.upsert(None, [Vector::new("zero", [0.0, 0.0])]) catch {
    _ => fail("upsert should not fail")
  }
  let result = index.query(None, [1.0, 0.0], 1) catch {
    _ => fail("query should not fail")
  }
  assert_true(result.matches[0].score == 0.0)
}

///|
test "parse_query_response decodes the documented body" {
  let body = "{\"namespace\":\"docs\",\"matches\":[{\"id\":\"a\",\"score\":0.9},{\"id\":\"b\",\"score\":0.1}]}"
  let result = parse_query_response(body) catch {
    _ => fail("the documented body should decode")
  }
  assert_true(result.ns_name == "docs")
  assert_true(result.matches.length() == 2)
  assert_true(result.matches[0].id == "a")
  assert_true(result.matches[0].score > result.matches[1].score)
}

///|
test "a body without matches fails with a decode error" {
  let rejected = try {
    ignore(parse_query_response("{\"namespace\":\"docs\"}"))
    false
  } catch {
    Decode(_) => true
    _ => false
  }
  assert_true(rejected)
}

///|
test "classify_http_error maps 404 to NotFound" {
  match classify_http_error(404, "missing") {
    NotFound(detail) => assert_true(detail == "missing")
    _ => fail("404 should become NotFound")
  }
}

///|
test "build_upsert_body always names the namespace" {
  let body = build_upsert_body("docs", [Vector::new("a", [1.0, 2.0])])
  assert_true(body.contains("\"vectors\""))
  assert_true(body.contains("\"namespace\":\"docs\""))
  assert_true(body.contains("\"values\""))
}

///|
test "build_query_body carries the vector and topK" {
  let body = build_query_body("docs", [1.0, 0.0], 3)
  assert_true(body.contains("\"vector\""))
  assert_true(body.contains("\"topK\":3"))
  assert_true(body.contains("\"namespace\":\"docs\""))
}

///|
test "unsupported operations are refused instead of mis-encoded" {
  let rejected = try {
    check_operation("upsert_documents")
    false
  } catch {
    Unsupported(_) => true
    _ => false
  }
  assert_true(rejected)
  let accepted = try {
    check_operation("query")
    true
  } catch {
    _ => false
  }
  assert_true(accepted)
}

///|
test "the redacted header list hides the api key" {
  let config = ClientConfig::new("secret-value", "https://idx-example.svc.pinecone.io")
  let headers = config.redacted_headers()
  assert_true(headers[0].0 == "Api-Key")
  assert_true(headers[0].1 == "***")
  assert_true(pinned_api_version() == "2026-10")
}

///|
test "metric names round trip through the wire spelling" {
  match Metric::parse("dotproduct") {
    Some(DotProduct) => ()
    _ => fail("dotproduct should parse")
  }
  assert_true(Euclidean.wire_name() == "euclidean")
  assert_true(Metric::parse("manhattan") is None)
}

///|
test "parse_upsert_response reports the upserted count" {
  let count = parse_upsert_response("{\"upsertedCount\":2}") catch {
    _ => -1
  }
  assert_true(count == 2)
}
