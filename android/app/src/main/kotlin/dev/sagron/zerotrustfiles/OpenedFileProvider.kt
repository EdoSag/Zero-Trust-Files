package dev.sagron.zerotrustfiles

import androidx.core.content.FileProvider

/**
 * The provider behind "Open in another app". A class of its own, so its
 * manifest entry can't collide with a plugin's FileProvider.
 */
class OpenedFileProvider : FileProvider()
