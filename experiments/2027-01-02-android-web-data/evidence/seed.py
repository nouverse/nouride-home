"""One conversation of thirty turns, as its person would write it: seed.py <base> <password>. Prints its id."""
import json
import sys
import time
import urllib.parse
import urllib.request

BASE, PASSWORD = sys.argv[1] + "/api/control", sys.argv[2]
THINGS = "coffee beans,oat milk,dish soap,batteries,bin bags,cat food,rice,light bulbs,baking paper,olive oil,tissues,apples,printer paper,green tea,yoghurt,sponges,salt,onions,toothpaste,flour,eggs,honey,tomatoes,pasta,a birthday card,pumpkin,mushrooms,risotto rice,lemons,ginger".split(",")
cookie = ""


def call(path: str, body: dict | None = None):
    head = {"content-type": "application/json", **({"cookie": cookie} if cookie else {})}
    request = urllib.request.Request(BASE + path, data=None if body is None else json.dumps(body).encode(), headers=head)
    with urllib.request.urlopen(request, timeout=60) as response:
        return response.headers, json.loads(response.read() or b"{}")


headers, _ = call("/auth/login", {"username": "e2e", "password": PASSWORD})
cookie = headers["set-cookie"].split(";")[0]
session = None
for thing in THINGS:
    _, sent = call("/chat/send", {"text": f"Please put {thing} on the shopping list", **({"sessionId": session} if session else {"agent": "nova"})})
    session = sent["sessionId"]
    for _ in range(300):
        _, live = call(f"/sessions/{urllib.parse.quote(session, safe='')}/live?after=0")
        turn = live.get("turn")
        if turn and turn.get("messageId") == sent["messageId"] and turn.get("status") != "running":
            break
        time.sleep(0.1)
    else:
        raise SystemExit(f"no answer to {thing}")
print(session)
