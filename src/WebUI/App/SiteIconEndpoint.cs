using Tempest.Application.Common.Messaging;
using Tempest.Application.Settings.Queries;

namespace Tempest.WebUI.App;

internal static class SiteIconEndpoint
{
    public static void MapSiteIconEndpoint(this IEndpointRouteBuilder endpoints) =>
        endpoints.MapGet("/site-icon", async (ISender sender, HttpContext context) =>
        {
            context.Response.Headers.CacheControl = "no-store";
            var result = await sender.Send(new GetSiteIconQuery(), context.RequestAborted);

            return result.IsSuccess && result.Value is { } icon
                ? Results.File(icon.Content, icon.ContentType)
                : Results.Redirect("~/favicon.svg");
        });
}
