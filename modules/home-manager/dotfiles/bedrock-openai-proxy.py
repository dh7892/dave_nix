#!/usr/bin/env python3
"""
Minimal OpenAI-compatible proxy for Amazon Bedrock Converse API.

Listens on a local port and translates:
  POST /v1/chat/completions (OpenAI format)
→ Bedrock Converse API (via boto3)
→ OpenAI-format response

Used by agentsview insights, which needs an OpenAI-compatible endpoint.
"""

import json
import os
import uuid
from http.server import HTTPServer, BaseHTTPRequestHandler

import boto3

BEDROCK_REGION = os.environ.get("BEDROCK_PROXY_REGION", "eu-west-1")
DEFAULT_MODEL = os.environ.get("BEDROCK_PROXY_MODEL", "eu.anthropic.claude-sonnet-4-6")
PORT = int(os.environ.get("BEDROCK_PROXY_PORT", "18081"))


def openai_to_bedrock_messages(messages):
    """Convert OpenAI messages to Bedrock Converse format."""
    system = []
    conversation = []
    for msg in messages:
        role = msg.get("role", "user")
        content = msg.get("content", "")
        if role == "system":
            system.append({"text": content})
        else:
            bedrock_role = "assistant" if role == "assistant" else "user"
            conversation.append({
                "role": bedrock_role,
                "content": [{"text": content}],
            })
    return system, conversation


def bedrock_to_openai_response(response, model):
    """Convert Bedrock Converse response to OpenAI chat completion format."""
    output = response.get("output", {})
    message = output.get("message", {})
    content_blocks = message.get("content", [])
    text = "".join(b.get("text", "") for b in content_blocks)

    usage = response.get("usage", {})

    return {
        "id": f"chatcmpl-{uuid.uuid4().hex[:12]}",
        "object": "chat.completion",
        "model": model,
        "choices": [{
            "index": 0,
            "message": {"role": "assistant", "content": text},
            "finish_reason": "stop",
        }],
        "usage": {
            "prompt_tokens": usage.get("inputTokens", 0),
            "completion_tokens": usage.get("outputTokens", 0),
            "total_tokens": usage.get("inputTokens", 0) + usage.get("outputTokens", 0),
        },
    }


class ProxyHandler(BaseHTTPRequestHandler):
    client = None

    def do_POST(self):
        if self.path not in ("/v1/chat/completions", "/chat/completions"):
            self.send_error(404, "Not found")
            return

        length = int(self.headers.get("Content-Length", 0))
        body = json.loads(self.rfile.read(length)) if length else {}

        model = body.get("model", DEFAULT_MODEL)
        messages = body.get("messages", [])
        max_tokens = body.get("max_tokens", 4096)

        system, conversation = openai_to_bedrock_messages(messages)

        if ProxyHandler.client is None:
            ProxyHandler.client = boto3.client(
                "bedrock-runtime", region_name=BEDROCK_REGION
            )

        try:
            kwargs = {
                "modelId": model,
                "messages": conversation,
                "inferenceConfig": {"maxTokens": max_tokens},
            }
            if system:
                kwargs["system"] = system

            response = ProxyHandler.client.converse(**kwargs)
            result = bedrock_to_openai_response(response, model)

            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.end_headers()
            self.wfile.write(json.dumps(result).encode())
        except Exception as e:
            self.send_response(500)
            self.send_header("Content-Type", "application/json")
            self.end_headers()
            error = {"error": {"message": str(e), "type": "server_error"}}
            self.wfile.write(json.dumps(error).encode())

    def do_GET(self):
        if self.path == "/health":
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.end_headers()
            self.wfile.write(json.dumps({"status": "ok"}).encode())
        else:
            self.send_error(404, "Not found")

    def log_message(self, format, *args):
        import sys
        sys.stderr.write("%s - - [%s] %s\n" % (self.client_address[0], self.log_date_time_string(), format % args))
        sys.stderr.flush()


if __name__ == "__main__":
    server = HTTPServer(("127.0.0.1", PORT), ProxyHandler)
    print(f"Bedrock OpenAI proxy listening on http://127.0.0.1:{PORT}")
    print(f"  Region: {BEDROCK_REGION}  Model: {DEFAULT_MODEL}")
    server.serve_forever()
