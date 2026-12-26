import {defineConfig} from 'vite';

// Committed assets with checksums for the "asset" helper (no node required for deployment)
export default defineConfig({
  base: './',
  publicDir: false,
  build: {
    cssCodeSplit: false,
    emptyOutDir: true,
    outDir: 'public/assets',
    rollupOptions: {
      input: 'assets/main.js',
      output: {assetFileNames: 'mojolicious.[hash][extname]', entryFileNames: 'mojolicious.[hash].js'}
    }
  }
});
