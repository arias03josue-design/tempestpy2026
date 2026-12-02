using Tempest.Application.Common.Files;

namespace Tempest.Application.Settings;

public sealed record SiteIconDto(byte[] Content, string ContentType)
{
    internal static SiteIconDto? FromContent(byte[]? content)
    {
        if (content is null)
        {
            return null;
        }

        if (ImageFormat.Detect(content) == ImageFormat.Png)
        {
            return new SiteIconDto(content, ImageFormat.Png.ContentType);
        }

        // ICO header: reserved word, image type, count, and at least one directory entry.
        return content.Length > 22 && content.AsSpan().StartsWith("\0\0\u0001\0"u8) && (content[4] != 0 || content[5] != 0)
            ? new SiteIconDto(content, "image/vnd.microsoft.icon")
            : null;
    }
}
