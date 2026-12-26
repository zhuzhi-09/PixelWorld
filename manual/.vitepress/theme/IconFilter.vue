<script setup>
import { iconQuery } from './icon-query.js'
</script>

<template>
  <input
    v-model="iconQuery"
    class="icon-filter"
    type="search"
    placeholder="筛选图标名…"
    aria-label="筛选图标"
    autocomplete="off"
  >
</template>
