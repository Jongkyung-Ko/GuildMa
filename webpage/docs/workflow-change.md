# 홈페이지 배포를 위한 워크플로 변경안 (미적용)

대상: `.github/workflows/web-preview.yml`

- 게임 주소: https://jongkyung-ko.github.io/GuildMa/ (변경 없음)
- 홈페이지 주소: https://jongkyung-ko.github.io/GuildMa/home/

기존 단계는 모두 그대로 두고, **Validate HTML / WASM / PCK / JS 다음, Upload GitHub Pages artifact 바로 앞**에 아래 별도 단계를 추가합니다. 게임 내보내기 단계 `Export Web to build/web (leave repo web/ untouched)`도 한 글자도 바꾸지 않습니다.

```yaml
      - name: Copy homepage to build/web/home
        run: |
          set -euo pipefail
          if [ -e build/web/home ]; then
            echo "FAIL: build/web/home already exists" >&2
            exit 1
          fi
          mkdir -p build/web/home
          cp index.html build/web/home/index.html
          cp -a webpage build/web/home/webpage
```

기존 게임 캐시 처리와 검증이 끝난 뒤 홈페이지를 추가하므로 게임 파일을 다시 수정하지 않습니다. `build/web/home`이 이미 있으면 덮어쓰지 않고 중단합니다. 저장소 루트에는 홈페이지 `index.html`만, 나머지 홈페이지 파일은 `webpage/`에만 둡니다.

## Godot 내보내기 확인

Web과 Windows Desktop 프리셋 모두 `export_filter="all_resources"`, `include_filter=""`입니다. HTML은 Godot가 기본적으로 가져오는 리소스가 아니며, `webpage/.gdignore`는 그 폴더 전체를 무시하게 합니다. 같은 필터를 사용한 별도의 작은 Godot 4.3 테스트 프로젝트에서 두 프리셋으로 PCK를 내보냈고, 루트 `index.html`과 `webpage/` 파일이 모두 포함되지 않았습니다. 실제 전체 게임을 다시 내보낸 테스트는 아닙니다.

더 확실히 제외하고 싶다면 나중에 각 프리셋의 기존 `exclude_filter` 뒤에 `,index.html,webpage/*`를 추가할 수 있습니다. 이는 제안일 뿐이며 `export_presets.cfg`는 수정하지 않았습니다.

## 참고

홈페이지 전체 폴더를 복사하면 `webpage/docs/`의 문서도 `/GuildMa/home/webpage/docs/`에서 공개됩니다.
