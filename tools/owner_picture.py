"""Cuts the owner out of a drawn card and packs the picture for the "You met the owner" screen.
python3 tools/owner_picture.py <picture> <x,y of the photo's four corners: top left, top right, bottom right, bottom left>
Writes src/shared/Interface/OwnerPicture.luau. Needs: pip install pillow numpy opencv-python lz4."""
import base64, sys
import cv2
import lz4.block
import numpy as np
from PIL import Image

W, H = 340, 340
image = cv2.imread(sys.argv[1])
corners = np.float32([[float(v) for v in p.split(",")] for p in sys.argv[2:6]])
k = 3
flat = cv2.warpPerspective(image, cv2.getPerspectiveTransform(corners, np.float32([[0, 0], [W * k, 0], [W * k, H * k], [0, H * k]])), (W * k, H * k), flags=cv2.INTER_CUBIC)
b, g, r = [flat[..., i].astype(np.float32) for i in range(3)]
# Behind is lime, light or dark: much more green than blue. Nothing on the owner is.
lime = (np.minimum(g, r) - b) / np.maximum(g, 1)
lime[np.minimum(g, r) - b < 26] = 0  # nearly black says nothing
sure = np.where(lime > 0.55, cv2.GC_BGD, np.where(lime > 0.32, cv2.GC_PR_BGD, np.where(lime < 0.12, cv2.GC_FGD, cv2.GC_PR_FGD))).astype(np.uint8)
edge = 12
sure[:edge], sure[:, -edge:], sure[:, :edge] = cv2.GC_BGD, cv2.GC_BGD, cv2.GC_BGD
sure[:int(H * k * 0.10)] = cv2.GC_BGD
cv2.grabCut(flat, sure, None, np.zeros((1, 65)), np.zeros((1, 65)), 3, cv2.GC_INIT_WITH_MASK)
solid = ((sure == cv2.GC_FGD) | (sure == cv2.GC_PR_FGD)).astype(np.uint8)
count, label, stats, _ = cv2.connectedComponentsWithStats(solid)
for i in range(1, count):
    if stats[i, 4] < 6000:
        solid[label == i] = 0
count, label, stats, _ = cv2.connectedComponentsWithStats(1 - solid)
for i in range(1, count):
    if stats[i, 4] < 1200:
        solid[label == i] = 1  # a hole in the jumper
solid = cv2.erode(solid, np.ones((3, 3), np.uint8))
alpha = cv2.GaussianBlur(solid.astype(np.float32), (5, 5), 0)
# Lime that shines through at the edges is taken out.
g2, r2 = np.minimum(g, b * 1.12 + 8), np.minimum(r, b * 1.35 + 14)
isEdge = cv2.dilate((alpha < 0.98).astype(np.uint8), np.ones((9, 9), np.uint8)) > 0
rgb = np.stack([np.where(isEdge, r2, r), np.where(isEdge, g2, g), b], -1)
whole = np.dstack([rgb * alpha[..., None], alpha * 255])
whole = np.stack([cv2.resize(whole[..., i], (W, H), interpolation=cv2.INTER_AREA) for i in range(4)], -1)
whole[..., :3] = whole[..., :3] / np.maximum(whole[..., 3:], 1) * 255
small = Image.fromarray(np.clip(whole, 0, 255).astype(np.uint8), "RGBA")
few = small.quantize(256, method=Image.FASTOCTREE, dither=Image.NONE)
palette = np.array(few.getpalette("RGBA"), np.uint8).reshape(-1, 4)
palette = np.concatenate([palette, np.zeros((256 - len(palette), 4), np.uint8)])
data = lz4.block.compress(np.array(few).tobytes(), mode="high_compression", compression=12, store_size=False)
with open("src/shared/Interface/OwnerPicture.luau", "w") as f:
    f.write(f'-- Written by tools/owner_picture.py: the owner, cut out. 256 colours, then a number for each pixel.\nreturn {{ wide = {W}, tall = {H}, data = "{base64.b64encode(palette.tobytes() + data).decode()}" }}\n')
few.convert("RGBA").save("/tmp/owner.png")
print(len(data) // 1024, "KB")
