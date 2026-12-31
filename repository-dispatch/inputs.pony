use "collections"
use "json"
use req = "github_rest_api/request"

class val _Inputs
  let token: req.GitHubToken
  let owner: String
  let repo: String
  let event_type: String
  let payload: Array[(String, JSONValue)] val

  new val create(
    token': req.GitHubToken,
    owner': String,
    repo': String,
    event_type': String,
    payload': JSONObject)
  =>
    token = token'
    owner = owner'
    repo = repo'
    event_type = event_type'
    payload =
      recover val Array[(String, JSONValue)] .> concat(payload'.pairs()) end

primitive _ParseInputs
  fun apply(vars: Map[String, String] val): (_Inputs | String) =>
    let token =
      try req.MakeGitHubToken(_input(vars, "TOKEN")) as req.GitHubToken
      else return "Set token to a GitHub token."
      end
    let target = _input(vars, "REPOSITORY").split("/", 3)
    let bad_target = "Set repository to owner/repo."
    (let owner, let repo) =
      try (target(0)?, target(1)?) else return bad_target end
    if target.size() != 2 then return bad_target end
    if not (_valid(owner) and _valid(repo)) then return bad_target end
    let event_type = _input(vars, "EVENT-TYPE")
    if event_type == "" then return "Set event-type to an event name." end
    match JSONParser.parse(_input(vars, "CLIENT-PAYLOAD"))
    | let payload: JSONObject =>
      _Inputs(token, owner, repo, event_type, payload)
    else
      "Set client-payload to a JSON object."
    end

  fun _input(vars: Map[String, String] val, name: String): String =>
    vars.get_or_else("INPUT_" + name, "").clone() .> strip()

  fun _valid(part: String): Bool =>
    (part != "") and (part != ".") and (part != "..")
