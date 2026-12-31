FROM alpine:3.24
RUN apk add --no-cache ca-certificates openssl python3 py3-yaml
COPY action.yml /action.yml
COPY tests/integration.py /integration.py
ENTRYPOINT ["nice", "-n", "15", "sh", "-ec", "openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -nodes -keyout /tmp/key -out /tmp/cert -subj /CN=api.github.com -addext subjectAltName=DNS:api.github.com -days 1 && exec python3 /integration.py"]
