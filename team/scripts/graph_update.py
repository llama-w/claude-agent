"""graphify 코드 그래프 갱신 (코드만, LLM 토큰 0).

사용: python graph_update.py [작업 루트=.]
  - 작업 루트의 코드 파일만 AST 로 분석한다. 문서(md 등)는 넣지 않는다 (LLM 토큰이 들기 때문).
  - 결과: <루트>/graphify-out/ 의 graph.json, GRAPH_REPORT.md, graph-<부분>.html (한글 화면)
  - HTML 은 노드 5,000개를 넘으면 열기 어렵다. <루트>/graphify-out/parts.json 이 있으면 그 기준으로 나눈다.
      예: {"bdp": ["Backend/lx-daejeon-bdp"], "frontend": ["Frontend"], "infra": ["Env", "k6-test"]}
    없으면 전체가 5,000개 이하일 때 graph.html 하나, 넘으면 최상위 폴더별로 나눈다.
  - 묶음 이름은 "폴더 · 핵심 노드" 로 자동으로 붙인다.
"""
import json
import sys
import time
from collections import Counter
from pathlib import Path

from graphify.analyze import god_nodes, suggest_questions, surprising_connections
from graphify.build import build_from_json
from graphify.cluster import cluster, score_all
from graphify.detect import detect, save_manifest
from graphify.export import to_html, to_json
from graphify.extract import collect_files, extract
from graphify.report import generate

SL = chr(92)
HTML_LIMIT = 5000
NOISE = {"Props", "react", "Module", "Controller", "Injectable", "Column", "Entity",
         ".constructor()", ".onClose()", ".onChange()", "ApiTags", "ApiOperation"}
UI_KO = [
    ('placeholder="Search nodes..."', 'placeholder="노드 검색 (클래스·함수·파일 이름)"'),
    ("<h3>Node Info</h3>", "<h3>노드 정보</h3>"),
    ("Click a node to inspect it", "노드를 누르면 정보가 보입니다"),
    ("<h3>Communities</h3>", "<h3>묶음 (커뮤니티)</h3>"),
    (">Select All<", ">전체 선택<"),
    (">Light<", ">밝게<"), (">Dark<", ">어둡게<"),
    ('data-theme-choice="system">System<', 'data-theme-choice="system">시스템<'),
    ('">Type: ${', '">종류: ${'), ('">Community: ${', '">묶음: ${'),
    ('">Source: ${', '">파일: ${'), ('">Degree: ${', '">연결 수: ${'),
    (">Neighbors (${", ">연결된 노드 (${"),
    ("'Drag to reorder, or use the up and down arrow keys'", "'끌어서 순서 변경 (위·아래 화살표 키도 됨)'"),
    ('<html lang="en">', '<html lang="ko">'),
]


def norm(p):
    return str(p).replace(SL, "/")


def label_communities(G, comms, prefixes):
    labels = {}
    for cid, members in comms.items():
        dirs = Counter()
        for m in members:
            sf = norm(G.nodes[m].get("source_file", ""))
            for p in prefixes:
                if p and sf.startswith(p):
                    sf = sf[len(p):].lstrip("/")
                    break
            d = "/".join(Path(sf).parts[:-1]).replace("src/", "")
            dirs[d or "루트"] += 1
        top = dirs.most_common(1)[0][0] if dirs else "?"
        if top in ("", "src"):
            top = "루트"
        cands = sorted((m for m in members if G.nodes[m].get("label", "") not in NOISE), key=lambda m: -G.degree(m))
        key = norm(G.nodes[cands[0]].get("label", "")).split("/")[-1] if cands else ""
        labels[cid] = f"{top} · {key}" if key else top
    return labels


def write_html(H, out, prefixes):
    H = H.copy()
    H.remove_nodes_from([n for n in list(H) if H.degree(n) == 0])
    comms = cluster(H)
    to_html(H, comms, out, community_labels=label_communities(H, comms, prefixes))
    s = Path(out).read_text(encoding="utf-8")
    for a, b in UI_KO:
        s = s.replace(a, b)
    s = s.replace(f"{H.number_of_nodes()} nodes &middot; {H.number_of_edges()} edges &middot; {len(comms)} communities",
                  f"노드 {H.number_of_nodes()} &middot; 연결 {H.number_of_edges()} &middot; 묶음 {len(comms)}")
    Path(out).write_text(s, encoding="utf-8")
    return H.number_of_nodes()


def main():
    root = Path(sys.argv[1] if len(sys.argv) > 1 else ".").resolve()
    out_dir = root / "graphify-out"
    out_dir.mkdir(exist_ok=True)
    t0 = time.time()

    det = detect(root)
    code = det["files"].get("code", [])
    # parts.json 이 있으면 거기 적힌 폴더의 코드만 분석한다 (팀 작업 폴더·worktree·스크립트 묶음 제외용)
    parts_file = out_dir / "parts.json"
    if parts_file.exists():
        scope = [p for ps in json.loads(parts_file.read_text(encoding="utf-8")).values() for p in ps]
        def relp(f):
            p = Path(f)
            return norm(p.relative_to(root) if p.is_absolute() else p)
        code = [f for f in code if any(relp(f) == s or relp(f).startswith(s.rstrip("/") + "/") for s in scope)]
    det["files"] = {"code": code}
    det["total_files"] = len(code)
    files = []
    for f in code:
        files.extend(collect_files(Path(f)) if Path(f).is_dir() else [Path(f)])
    # root 를 꼭 넘긴다: 없으면 캐시에서 온 파일의 경로가 공통 상위 폴더 기준으로 잘린다 (graphify 동작)
    ext = extract(files, root=root)  # 바뀌지 않은 파일은 graphify 캐시를 쓴다
    ext.update({"hyperedges": [], "input_tokens": 0, "output_tokens": 0})

    G = build_from_json(ext)
    comms = cluster(G)
    cohesion = score_all(G, comms)
    rel_prefix = [norm(root) + "/"]
    labels = label_communities(G, comms, rel_prefix)
    gods = god_nodes(G)
    surprises = surprising_connections(G, comms)
    questions = suggest_questions(G, comms, labels)
    report = generate(G, comms, cohesion, labels, gods, surprises, det, {"input": 0, "output": 0},
                      root.name, suggested_questions=questions)
    (out_dir / "GRAPH_REPORT.md").write_text(report, encoding="utf-8")
    # force: 매번 전체를 새로 만들므로 노드가 줄어드는 것(범위 축소, 코드 삭제)도 그대로 반영한다
    to_json(G, comms, str(out_dir / "graph.json"), force=True)
    save_manifest(det["files"])

    parts_file = out_dir / "parts.json"
    if parts_file.exists():
        parts = json.loads(parts_file.read_text(encoding="utf-8"))
    elif G.number_of_nodes() <= HTML_LIMIT:
        parts = {"": [""]}
    else:
        tops = Counter(norm(d.get("source_file", "")).split("/")[0] for _, d in G.nodes(data=True))
        parts = {t: [t] for t, _ in tops.most_common() if t}
    htmls = []
    for name, prefixes in parts.items():
        keep = [n for n, d in G.nodes(data=True) if any(norm(d.get("source_file", "")).startswith(p) for p in prefixes)]
        H = G.subgraph(keep)
        if H.number_of_nodes() == 0:
            continue
        out = out_dir / (f"graph-{name}.html" if name else "graph.html")
        if H.number_of_nodes() > HTML_LIMIT:
            print(f"HTML 건너뜀: {out.name} 노드 {H.number_of_nodes()}개 (parts.json 으로 더 나누세요)")
            continue
        n = write_html(H, str(out), prefixes)
        htmls.append(f"{out.name}({n})")

    print(f"그래프 갱신: 노드 {G.number_of_nodes()} · 연결 {G.number_of_edges()} · 묶음 {len(comms)} · "
          f"코드 {len(code)}개 · LLM 토큰 0 · {time.time() - t0:.0f}초")
    print("HTML: " + ", ".join(htmls))


if __name__ == "__main__":
    main()
