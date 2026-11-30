///|
test "fixture failures identify DSL syntax, JSON syntax, or JSON model input" {
  let dsl = "model\n  schema 1.1\ntype user\n"
  let invalid_dsl = compare_fixture("dsl", "model\n  schema 1.1\ntype\n", "{}")
  assert_true(invalid_dsl.error.has_prefix("DSL input: E2000"))
  let invalid_json = compare_fixture("json", dsl, "{")
  assert_eq(invalid_json.error, "JSON input: invalid JSON")
  let invalid_model = compare_fixture("model", dsl, "[]")
  assert_true(invalid_model.error.has_prefix("JSON model: E2000"))
  let json = @model.model_to_json_string(@dsl.parse_model(dsl))
  let valid = compare_fixture("valid", dsl, json)
  assert_true(valid.dsl_to_json)
  assert_true(valid.json_to_model)
  assert_eq(valid.error, "")
}
