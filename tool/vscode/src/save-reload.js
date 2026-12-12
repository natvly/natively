function reloadForSave(setting, manual) {
  return setting === true || setting === 'all' || ((setting ?? 'manual') === 'manual' && manual);
}

module.exports = { reloadForSave };
