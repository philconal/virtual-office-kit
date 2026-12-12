# Virtual Office kit

[![kit](https://github.com/philconal/virtual-office-kit/actions/workflows/kit.yml/badge.svg)](https://github.com/philconal/virtual-office-kit/actions/workflows/kit.yml)

The 3D office kit (Blender + Python) of Virtual Office: props, layout and agent avatars as web GLBs. The other repos:
[virtual-office-backend](https://github.com/philconal/virtual-office-backend) (API, worker, deploy docs) and
[virtual-office-web](https://github.com/philconal/virtual-office-web) (browser app).

Requires Blender 5.x (`brew install --cask blender`).

```bash
python3 fetch_assets.py                          # CC0 textures, plants, HDRI from Poly Haven -> assets/
# assets/ is committed (all CC0), including the Quaternius character pack, which has no direct
# download link. out/ is committed too, so the kit is usable right after a clone.
blender -b -P build_office.py                    # build office, export web GLBs + layout -> out/
blender -b out/office.blend -P package_kit.py    # thumbnails, per-item .blend, catalog
```

Output in `out/kit/`, served as-is under `/kit/`: in production by the backend (its image copies `/srv/kit` from
`ghcr.io/philconal/vo-kit` and serves it from the API host), in dev by the web app's Vite server from this clone
([virtual-office-web](https://github.com/philconal/virtual-office-web), `KIT_DIR`). The web app reads it from `VITE_KIT_URL`,
default `<VITE_API_URL>/kit`, else `/kit`. The web app depends on the
`layout.json`/`manifest.json` schema and the prop ids (`CH_Agent`, `CH_Robot`, seat ids): only add to them, never rename
or remove; a breaking change takes two deploys (kit adds the new field, web switches, then kit drops the old one). The web repo's CI checks out this repo's `main` to test its path-finding against the real
`layout.json`/`manifest.json`.
- `items/<id>/<id>.glb`: one prop, Draco meshes + WebP textures, origin where it touches the floor (wall items: their back).
- `items/<id>/<id>.blend`: the same prop alone, textures packed, to edit in Blender.
- `items/<id>/thumbnail.png`, `items/<id>/info.json`: size (m), tris, materials, front side, source, license.
- `manifest.json`: every item's info; `catalog.html`: open it to browse the kit; `preview.png`: the full office.
- `env/lebombo_1k.hdr`: the web app's environment lighting (Poly Haven "Lebombo" 1k, CC0, the same file as drei's
  `apartment` preset, copied from pmndrs/drei-assets so the web CSP needs no third-party host). Not built by Blender.
- `layout.json` (three.js Y-up, metres, radians):
  - `instances`: `{prop, position, rotationY}` for every placed prop, plus `shell`: the room GLB.
  - `seats`: `{id, zone, instance, position, rotationY}`: the avatar transform for sitting there: feet on the floor under the seat centre, ready for the `Sit_*` clips.
  - `zones`: `{name: {x: [min, max], z: [min, max]}}`: lounge, reception, workspace, meeting_room.
  - `walls`: the same boxes for the outer walls and the meeting-room glass (with its door gap), for walking collision.

Also in `out/`: `office.blend` (whole scene) and `preview_office.png`.

### Using it in React Three Fiber

```tsx
import { useGLTF } from "@react-three/drei";
import layout from "./office/layout.json";

const url = (id: string) => `/office/items/${id}/${id}.glb`;

function Prop({ id, ...props }: { id: string } & JSX.IntrinsicElements["group"]) {
  const { scene } = useGLTF(url(id)); // drei decodes Draco by default
  return <primitive object={scene.clone()} {...props} />;
}

export function Office() {
  return (
    <>
      <Prop id={layout.shell} />
      {layout.instances.map((e, i) => (
        <Prop key={i} id={e.prop} position={e.position as [number, number, number]} rotation-y={e.rotationY} />
      ))}
    </>
  );
}

// Agent avatar: CH_Agent.glb is skinned (Unreal-mannequin skeleton) with looping clips
// Idle, Sit_Idle (lounge/meeting) and Sit_Typing (workstation seats).
import { useAnimations } from "@react-three/drei";
import { useEffect, useMemo } from "react";
import { SkeletonUtils } from "three-stdlib";

export function Agent({ seatId, clip }: { seatId: string; clip: "Idle" | "Sit_Idle" | "Sit_Typing" }) {
  const { scene, animations } = useGLTF(url("CH_Agent"));
  const avatar = useMemo(() => SkeletonUtils.clone(scene), [scene]); // skinned: plain clone() breaks bones
  const { actions } = useAnimations(animations, avatar);
  useEffect(() => { actions[clip]?.reset().fadeIn(0.3).play(); return () => { actions[clip]?.fadeOut(0.3); }; }, [clip]);
  const s = layout.seats.find((s) => s.id === seatId)!;
  return <primitive object={avatar} position={s.position} rotation-y={s.rotationY} />;
}
// Zone of a point: Object.entries(layout.zones).find(([, z]) => x >= z.x[0] && x <= z.x[1] && zz >= z.z[0] && zz <= z.z[1])
```

## CI

`kit.yml`: no Blender on CI (`out/kit` is committed); checks that `manifest.json` parses and every prop in `layout.json`
has its `.glb`. On `main` it pushes `ghcr.io/philconal/vo-kit:<sha>` and `latest`: a `FROM scratch` image holding only
`/srv/kit`. The kit has no deploy of its own: a kit change reaches production on the next backend deploy (any push to
the backend's `backend/`, or run its `backend` workflow by hand: Actions → backend → Run workflow on `main`).

## Licenses

Poly Haven assets (plants, vase, wood textures, HDRI): CC0. Quaternius characters (`CH_Agent` base body, hair): CC0.
`SM_*` props and the agent's clothes and clips are built by this project's scripts.
Skills in `.claude/skills/` come from arjun988/blender-skills (MIT, see `LICENSE-blender-skills`).
