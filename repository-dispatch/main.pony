use "cli"
use "files"
use "net"
use "pony_test"
use api = "github_rest_api"
use req = "github_rest_api/request"

actor Main
  """
  Send one repository dispatch event to GitHub.
  """
  new create(env: Env) =>
    """
    Read the action inputs from the runner environment.
    """
    ifdef "dispatch_tests" then
      PonyTest(env, _Tests)
    else
      let vars = EnvVars(env.vars)
      match \exhaustive\ _ParseInputs(vars)
      | let problem: String => _Fail(env, problem)
      | let inputs: _Inputs =>
        try
          let roots =
            FilePath(
              FileAuth(env.root),
              vars.get_or_else(
                "SSL_CERT_FILE", "/etc/ssl/certs/ca-certificates.crt"))
          let ssl =
            recover val
              SSLContext .> set_client_verify(true) .> set_authority(roots)?
            end
          let creds =
            req.Credentials(TCPConnectAuth(env.root), inputs.token, ssl)
          api.CreateRepositoryDispatch(
            inputs.owner, inputs.repo, inputs.event_type, creds, inputs.payload)
            .next[None](_Result~apply(env))
        else
          _Fail(env, "Cannot load the TLS certificate bundle.")
        end
      end
    end

primitive _Result
  fun apply(env: Env, result: req.DeletedOrError) =>
    match \exhaustive\ result
    | req.Deleted => env.out.print("GitHub accepted the event.")
    | let e: req.UnexpectedStatus if e.status() == 404 =>
      _Fail(env, "Repository not found or token lacks permission (HTTP 404).")
    | let e: req.UnexpectedStatus =>
      _Fail(env, "GitHub returned HTTP " + e.status().string() + ".")
    | let limited: req.RateLimited => _Fail(env, "GitHub rate limit exceeded.")
    | let failure: req.RequestError =>
      _Fail(env, "Dispatch failed. Check for delivery before retrying.")
    end

primitive _Fail
  fun apply(env: Env, message: String) =>
    env.err.print(message)
    env.exitcode(1)
