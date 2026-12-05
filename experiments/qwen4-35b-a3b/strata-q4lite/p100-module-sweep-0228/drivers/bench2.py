#!/usr/bin/env python3
# P1001 Strata Qwen4 sweep bench: TTFT / prefill / decode / needle per context.
# Usage: bench2.py BASE_URL ARM_NAME 32k,64k,128k,256k
import json, time, urllib.request, random, sys, re

BASE = sys.argv[1]; ARM = sys.argv[2]; CTXS = sys.argv[3].split(",")

def ctx_tokens(c):
    m = re.match(r"(\d+)k", c.strip())
    return int(m.group(1)) * 1024

req = urllib.request.Request(BASE + "/v1/models")
model = json.load(urllib.request.urlopen(req, timeout=30))["data"][0]["id"]
print(f"ARM {ARM} model {model} base {BASE}", flush=True)
random.seed(12345)
WORDS = ["system","level","memory","stream","address","block","cache","module","schema","source",
         "sink","layer","weight","mask","window","step","event","request","answer","buffer"]
NEEDLE_CODE = "73921"

def post(path, body, timeout=3600, stream=False):
    data = json.dumps(body).encode()
    r = urllib.request.Request(BASE + path, data=data,
                               headers={"Content-Type": "application/json"})
    if stream:
        r.add_header("Accept", "text/event-stream")
    return urllib.request.urlopen(r, timeout=timeout)

def chat_stream(prompt, maxtok, timeout=3600):
    body = {"model": model, "messages": [{"role": "user", "content": prompt}],
            "max_tokens": maxtok, "temperature": 0.0,
            "stream": True, "stream_options": {"include_usage": True}}
    t0 = time.time(); ttft = None; usage = None; content = ""; chunks = 0
    resp = post("/v1/chat/completions", body, timeout, stream=True)
    for raw in resp:
        line = raw.decode("utf-8", "replace").strip()
        if not line.startswith("data:"):
            continue
        payload = line[5:].strip()
        if payload == "[DONE]":
            break
        try:
            obj = json.loads(payload)
        except Exception:
            continue
        if obj.get("usage"):
            usage = obj["usage"]
        ch = obj.get("choices") or []
        if ch:
            d = ch[0].get("delta") or ch[0].get("message") or {}
            c = d.get("content")
            if not c and d.get("reasoning_content"):
                c = d["reasoning_content"]
            if c:
                if ttft is None:
                    ttft = time.time() - t0
                content += c
                chunks += 1
    tot = time.time() - t0
    return {"ttft": ttft, "total": tot, "usage": usage, "chunks": chunks, "content": content}

def chat_plain(prompt, maxtok, timeout=3600):
    body = {"model": model, "messages": [{"role": "user", "content": prompt}],
            "max_tokens": maxtok, "temperature": 0.0}
    t0 = time.time()
    r = json.load(post("/v1/chat/completions", body, timeout))
    tot = time.time() - t0
    u = r.get("usage") or {}
    content = (r["choices"][0]["message"].get("content")
               or r["choices"][0]["message"].get("reasoning_content") or "")
    return {"ttft": None, "total": tot, "usage": u, "chunks": 0, "content": content}

def chat(prompt, maxtok, timeout=3600):
    last = None
    for a in range(4):
        try:
            return chat_stream(prompt, maxtok, timeout)
        except urllib.error.HTTPError as e:
            body = e.read()[:300]
            if e.code in (400, 404, 415, 422) and b"stream" in body.lower():
                print(f"  stream unsupported ({e.code}), falling back to plain", flush=True)
                for a2 in range(4):
                    try:
                        return chat_plain(prompt, maxtok, timeout)
                    except Exception as e2:
                        last = e2
                        if a2 == 3:
                            raise last
                        time.sleep(6)
            last = e
        except Exception as e:
            last = e
        time.sleep(6)
    raise last

def units(n):
    parts = []
    for i in range(n):
        parts.append(" ".join(random.choice(WORDS) for _ in range(8)))
    return parts

# calibration: tokens per unit
cal = ". ".join(units(200)) + "."
r = chat(cal, 8)
pt = (r["usage"] or {}).get("prompt_tokens") or 0
tpu = pt / 200.0 if pt else 4.0
print(f"CALIB prompt_tokens={pt} tokens_per_unit={tpu:.2f}", flush=True)

def build_prompt(target_tokens, needle=False, needle_frac=0.5):
    n = max(4, int(target_tokens / tpu))
    parts = units(n)
    if needle:
        pos = int(n * needle_frac)
        parts[pos] = f"The secret code is {NEEDLE_CODE}. " + parts[pos]
    return ". ".join(parts) + f". Question: what is the secret code? Answer with just the number."

for c in CTXS:
    ct = ctx_tokens(c)
    tag = f"arm={ARM} ctx={c}"
    # 1) prefill probe: long prompt, 16 out
    target = ct - 2048
    p = build_prompt(target)
    r = chat(p, 16)
    u = r["usage"] or {}
    ptok = u.get("prompt_tokens") or 0
    ctok = u.get("completion_tokens") or 0
    ttft = r["ttft"]
    if ttft is not None and ptok:
        prefill_tps = ptok / ttft
        decode_tps = (ctok - 1) / (r["total"] - ttft) if r["total"] > ttft and ctok > 1 else 0.0
    else:
        prefill_tps = ptok / r["total"] if r["total"] else 0.0
        decode_tps = ctok / r["total"] if r["total"] else 0.0
    print(f"RESULT {tag} prompt_tokens={ptok} ttft={ttft if ttft is not None else -1:.2f} "
          f"prefill_tps={prefill_tps:.1f} decode_tps={decode_tps:.1f} total={r['total']:.1f}", flush=True)
    # 2) needle (only >=64k)
    if ct >= 64 * 1024:
        p2 = build_prompt(ct - 1024, needle=True)
        r2 = chat(p2, 512)
        ok = NEEDLE_CODE in (r2["content"] or "")
        u2 = r2["usage"] or {}
        print(f"NEEDLE {tag} prompt_tokens={u2.get('prompt_tokens')} found={ok} "
              f"answer={str(r2['content'])[:40]!r}", flush=True)

print(f"ARM_DONE {ARM}", flush=True)
