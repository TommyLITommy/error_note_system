const { DIFFICULTY_LABELS } = require('../../utils/constants')
const { plainTextPreview } = require('../../utils/contentHtml')

Component({
  properties: {
    item: { type: Object, value: {} },
    displayIndex: { type: Number, value: 1 },
    isPrivate: { type: Boolean, value: true },
    showDelete: { type: Boolean, value: false },
    showContribute: { type: Boolean, value: false },
    showCollect: { type: Boolean, value: false },
  },
  data: {
    difficultyLabel: '',
    preview: '',
  },
  observers: {
    item(item) {
      if (!item) return
      this.setData({
        difficultyLabel: DIFFICULTY_LABELS[item.difficulty] || '未知',
        preview: plainTextPreview(item.title, 160),
      })
    },
  },
  methods: {
    onDetail() {
      this.triggerEvent('detail', { item: this.data.item, displayIndex: this.data.displayIndex })
    },
    onContribute() {
      this.triggerEvent('contribute', { item: this.data.item })
    },
    onCollect() {
      this.triggerEvent('collect', { item: this.data.item })
    },
    onDelete() {
      this.triggerEvent('delete', { item: this.data.item })
    },
  },
})
