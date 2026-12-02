// Explicitly set the Turbopack root to avoid Next inferring workspace root.
// This resolves to the repository root (two levels up).
import path from 'node:path';
const ROOT = path.resolve(import.meta.dirname, '../../');

export default {
  // Write Next's build output to `apps/parable-bloom-site/build` so deploy
  // systems (e.g. Cloudflare Pages) can find artifacts in a predictable path.
  distDir: 'build',
  turbopack: {
    root: ROOT,
  },
  // Enable static export for fully static builds (for Cloudflare Pages, etc)
  output: 'export',
  // Static export cannot use the default Image Optimization API.
  images: {
    unoptimized: true,
  },
  experimental: {
    agentUpgrade: 'security',
  },
};
