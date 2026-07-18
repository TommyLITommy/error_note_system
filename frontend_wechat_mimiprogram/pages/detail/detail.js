const { DIFFICULTY_LABELS } = require('../../utils/constants')
const { toRichTextHtml } = require('../../utils/contentHtml')

Page({
  data: {
    displayIndex: 1,
    isPrivate: false,
    difficultyLabel: '',
    titleHtml: '',
    answerHtml: '',
    analysisHtml: '',
    personalNote: '',
    subjectName: '',
    typeName: '',
    questionId: '',
  },

  onLoad(options) {
    this.setData({
      displayIndex: Number(options.displayIndex) || 1,
      isPrivate: options.isPrivate === '1',
    })
    const channel = this.getOpenerEventChannel()
    channel.on('questionData', (item) => this.applyItem(item))
  },

  applyItem(item) {
    if (!item) return
    this.setData({
      difficultyLabel: DIFFICULTY_LABELS[item.difficulty] || '未知',
      titleHtml: toRichTextHtml(item.title),
      answerHtml: toRichTextHtml(item.answer || '（暂无答案）'),
      analysisHtml: item.analysis ? toRichTextHtml(item.analysis) : '',
      personalNote: item.personal_note || '',
      subjectName: item.subject_name || '',
      typeName: item.question_type_name || '',
      questionId: item.question_id || item.id || '',
    })
  },
})
