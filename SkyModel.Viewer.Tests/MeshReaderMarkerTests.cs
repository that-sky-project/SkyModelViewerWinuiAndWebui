using System.Buffers.Binary;
using SkyModel.Core.Parsing;

namespace SkyModel.Viewer.Tests;

public sealed class MeshReaderMarkerTests
{
    [Theory]
    [InlineData(0)]
    [InlineData(5)]
    [InlineData(6)]
    public void ReadsPayloadAfterMarkerBlock(int markerCount)
    {
        var mesh = TgcMeshReader.ReadMesh(CreateMeshWithMarkers(markerCount), "test.mesh", "test");

        Assert.Equal(0x20, mesh.Version);
        Assert.Empty(mesh.Vertices);
        Assert.Empty(mesh.Indices);
    }

    [Fact]
    public void RejectsNegativeMarkerCount()
    {
        var raw = CreateMeshWithMarkers(0);
        BinaryPrimitives.WriteInt32LittleEndian(raw.AsSpan(0x4a), -1);

        Assert.Throws<InvalidDataException>(() => TgcMeshReader.ReadMesh(raw, "test.mesh", "test"));
    }

    private static byte[] CreateMeshWithMarkers(int markerCount)
    {
        var baseOffset = 0x4e + markerCount * 112;
        const int payloadSize = 179;
        var raw = new byte[baseOffset + 12 + payloadSize];
        BinaryPrimitives.WriteInt32LittleEndian(raw.AsSpan(0), 0x20);
        BinaryPrimitives.WriteInt32LittleEndian(raw.AsSpan(0x4a), markerCount);
        BinaryPrimitives.WriteInt32LittleEndian(raw.AsSpan(baseOffset), 0);
        BinaryPrimitives.WriteInt32LittleEndian(raw.AsSpan(baseOffset + 4), payloadSize);
        BinaryPrimitives.WriteInt32LittleEndian(raw.AsSpan(baseOffset + 8), payloadSize);
        return raw;
    }
}
