extends Node
## الإعلانات. الحين محاكاة بس (الإعلان "ينجح" دائماً).
## ⚠️ قبل النشر: نركّب إضافة AdMob لـ Godot ونربط show_rewarded و show_interstitial فيها.


## إعلان بمكافأة. يرجع true إذا شاهده للآخر.
func show_rewarded() -> bool:
	await get_tree().create_timer(0.4).timeout
	return true


func show_interstitial() -> void:
	if Game.no_ads:
		return
	await get_tree().create_timer(0.2).timeout
