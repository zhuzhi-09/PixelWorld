<script setup>
import { computed } from 'vue'
import icons from '../../public/icons/icons.json'
import { iconQuery } from './icon-query.js'

const props = defineProps({ group: { type: String, required: true } })

const shown = computed(() => {
  const q = iconQuery.value.trim().toLowerCase()
  return icons[props.group].filter((icon) => icon.file.toLowerCase().includes(q))
})
</script>

<template>
  <div class="icon-grid">
    <a
      v-for="icon in shown"
      :key="icon.file"
      class="icon-card"
      :class="{ mono: group !== 'app' }"
      :href="`icons/${icon.file}`"
      download
    >
      <img :src="`icons/${icon.file}`" :alt="icon.name" width="28" height="28" loading="lazy">
      <span class="icon-name">{{ icon.name }}</span>
      <span class="icon-file">{{ icon.file }}</span>
    </a>
  </div>
</template>
