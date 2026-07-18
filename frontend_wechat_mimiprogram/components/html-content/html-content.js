Component({
  properties: {
    content: { type: String, value: '' },
  },
  data: {
    nodes: '',
  },
  observers: {
    content(val) {
      const { toRichTextHtml } = require('../../utils/contentHtml')
      this.setData({ nodes: toRichTextHtml(val) })
    },
  },
})
