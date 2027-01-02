#!/usr/bin/env bash
# Converts class-diagram.adoc into class-diagram.html with Asciidoctor.
# Run it again after each change to the document. The same input always gives the same output.
# Usage: to-html.sh
# Both files are in the folder of this script.
# Requires asciidoctor or Docker. The browser loads mermaid from a CDN to draw the diagrams.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"
in=class-diagram.adoc
out=class-diagram.html
[ -f "$in" ] || { echo "$in not found in $PWD" >&2; exit 1; }

# "nofooter" removes the "Last updated" time, which changes the output.
args=(-S safe -a nofooter -a webfonts! -a max-width=100% -o - "$in")

if command -v asciidoctor >/dev/null; then
  html=$(asciidoctor "${args[@]}")
elif command -v docker >/dev/null; then
  html=$(docker run --rm --network none -v "$PWD:/documents:ro" asciidoctor/docker-asciidoctor asciidoctor "${args[@]}")
else
  echo "Install asciidoctor or Docker." >&2
  exit 1
fi

{
  # Put the mermaid script before the last two lines: </body> and </html>.
  head -n -2 <<<"$html"
  cat <<'HTML'
<script src="https://cdn.jsdelivr.net/npm/mermaid@11.4.1/dist/mermaid.min.js"></script>
<script>
  // Without a connection, "mermaid" does not exist and the page shows the source of the diagram.
  if (window.mermaid) {
    document.querySelectorAll('code.language-mermaid').forEach(code => {
      const div = document.createElement('div');
      div.className = 'mermaid';
      div.textContent = code.textContent;
      code.parentElement.replaceWith(div);
    });
    mermaid.initialize({ startOnLoad: false });
    mermaid.run();
  }
</script>
</body>
</html>
HTML
} > "$out"

echo "$PWD/$out"
