using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Tempest.Infrastructure.Persistence.Migrations
{
    /// <inheritdoc />
    public partial class AddStoreSiteIcon : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<byte[]>(
                name: "SiteIcon",
                table: "StoreSettings",
                type: "BLOB",
                nullable: true);

            migrationBuilder.AddColumn<Guid>(
                name: "SiteIconVersion",
                table: "StoreSettings",
                type: "TEXT",
                nullable: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "SiteIcon",
                table: "StoreSettings");

            migrationBuilder.DropColumn(
                name: "SiteIconVersion",
                table: "StoreSettings");
        }
    }
}
