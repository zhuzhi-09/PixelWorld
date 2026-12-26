import Theme from 'vitepress/theme-without-fonts'
import IconFilter from './IconFilter.vue'
import IconGrid from './IconGrid.vue'
import './tokens.css'
import './style.css'

export default {
  extends: Theme,
  enhanceApp({ app }) {
    app.component('IconFilter', IconFilter)
    app.component('IconGrid', IconGrid)
  },
}
