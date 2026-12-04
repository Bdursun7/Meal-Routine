export const AVATAR_MAX_BYTES = 1_048_576
export const AVATAR_MIN_BYTES = 32

export type AvatarContentType = 'image/jpeg' | 'image/png'

/** JPEG and PNG only. HEIC is converted to JPEG on the phone before upload. */
export function avatarContentType(header: string | undefined): AvatarContentType | null {
  const type = header?.split(';')[0]?.trim().toLowerCase()
  if (type === 'image/jpeg' || type === 'image/jpg') return 'image/jpeg'
  if (type === 'image/png') return 'image/png'
  return null
}

export function avatarBytesMatch(type: AvatarContentType, bytes: Buffer): boolean {
  if (bytes.length < AVATAR_MIN_BYTES || bytes.length > AVATAR_MAX_BYTES) return false
  if (type === 'image/jpeg') return bytes[0] === 0xff && bytes[1] === 0xd8 && bytes[2] === 0xff
  return bytes[0] === 0x89 && bytes[1] === 0x50 && bytes[2] === 0x4e && bytes[3] === 0x47
}
