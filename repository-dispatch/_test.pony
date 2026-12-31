use "cli"
use "pony_test"

primitive \nodoc\ _Tests is TestList
  fun tag tests(test: PonyTest) =>
    test(_TestInputs)
    test(_TestInvalidInputs)

class \nodoc\ iso _TestInputs is UnitTest
  fun name(): String => "dispatch/inputs"

  fun apply(h: TestHelper) ? =>
    let inputs =
      _ParseInputs(EnvVars(
        [
          "INPUT_TOKEN= fixture== "
          "INPUT_REPOSITORY= org/project "
          "INPUT_EVENT-TYPE= image-pushed\n"
          "INPUT_CLIENT-PAYLOAD={\"version\":\"a=b\"}"
        ])) as _Inputs
    h.assert_eq[String]("fixture==", inputs.token())
    h.assert_eq[String]("org", inputs.owner)
    h.assert_eq[String]("project", inputs.repo)
    h.assert_eq[String]("image-pushed", inputs.event_type)
    h.assert_eq[USize](1, inputs.payload.size())
    (let key, let value) = inputs.payload(0)?
    h.assert_eq[String]("version", key)
    h.assert_eq[String]("a=b", value as String)

class \nodoc\ iso _TestInvalidInputs is UnitTest
  fun name(): String => "dispatch/invalid-inputs"

  fun apply(h: TestHelper) =>
    for target in ["org"; "/repo"; "org/"; "org/a/b"; "./b"; "a/.."].values() do
      h.assert_true(_failed(_parse(where target' = target)))
    end
    for payload in [""; "{"; "[]"; "null"; "1"; "{}{}"].values() do
      h.assert_true(_failed(_parse(where payload' = payload)))
    end
    h.assert_true(_failed(_parse(where token' = " ")))
    h.assert_true(_failed(_parse(where token' = "bad token")))
    h.assert_true(_failed(_parse(where event' = " ")))

  fun _parse(
    target': String = "org/repo",
    payload': String = "{}",
    token': String = "fixture",
    event': String = "test")
    : (_Inputs | String)
  =>
    _ParseInputs(EnvVars(
      [
        "INPUT_TOKEN=" + token'
        "INPUT_REPOSITORY=" + target'
        "INPUT_EVENT-TYPE=" + event'
        "INPUT_CLIENT-PAYLOAD=" + payload'
      ]))

  fun _failed(result: (_Inputs | String)): Bool =>
    match result
    | let problem: String => true
    else false
    end
