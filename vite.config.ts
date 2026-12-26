import { defineConfig } from 'vite'

// Keep three.js, which builds the meshes, cacheable apart from the station.
export default defineConfig({
  base: './',
  worker:{format:'es'},
  build:{
    rolldownOptions:{
      output:{
        codeSplitting:{
          groups:[{name:'three',test:/node_modules\/three\//}]
        }
      }
    }
  }
})
