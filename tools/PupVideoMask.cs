using System;
using System.Collections.Generic;
using System.IO;

// Video matte for art-source/pup.gif. Decode all GIF disposal modes with
// FFmpeg first. Preserve the framing and erratic beat of the original clip.
public static class PupVideoMask
{
    const int Width = 200, Height = 194, Length = Width * Height;
    const int FrameBytes = Width * 203 * 4, Frames = 28;
    const int StepX = 204, StepY = 198, Columns = 7;
    // Last visible rows of the left paw. The baked floor shadow in the
    // source is almost black even when that paw is lifted several pixels.
    static readonly int[] Paw = {187,187,187,187,186,186,185,184,185,186,187,187,187,187,187,185,180,177,179,181,178,180,184,186,187,187,187,187};

    static int FloorLimit(int n, int x)
    {
        if (x < 77) return Paw[n];
        int right = n >= 17 && n <= 21 ? 115 : 108;
        if (x < 96) return Math.Min(186 - (96-x)*(96-x)/85, Paw[n] + (x - 77) * 2 / 3);
        if (x < right) return 186;
        return Math.Min(191, 186 + (x - right) / 2);
    }

    static bool[] Visit(bool[] mask, int seed, bool positive)
    {
        var visited = new bool[Length];
        var queue = new Queue<int>();
        void Add(int i)
        {
            if (visited[i] || mask[i] != positive) return;
            visited[i] = true;
            queue.Enqueue(i);
        }
        if (seed >= 0) Add(seed);
        else
        {
            for (int x = 0; x < Width; x++) { Add(x); Add(Length - Width + x); }
            for (int y = 0; y < Height; y++) { Add(y * Width); Add((y + 1) * Width - 1); }
        }
        while (queue.Count > 0)
        {
            int i = queue.Dequeue();
            if (i % Width > 0) Add(i - 1);
            if (i % Width < Width - 1) Add(i + 1);
            if (i >= Width) Add(i - Width);
            if (i < Length - Width) Add(i + Width);
        }
        return visited;
    }

    public static void Build(string input, string output)
    {
        var pixels = File.ReadAllBytes(input);
        if (pixels.Length != FrameBytes * Frames)
            throw new InvalidDataException("Expected 28 frames at 200 x 203.");
        var atlas = new byte[StepX * Columns * StepY * 4 * 4];
        var foreground = new bool[Length];
        for (int n = 0; n < Frames; n++)
        {
            int frame = FrameBytes * n;
            for (int i = 0; i < Length; i++)
            {
                int p = frame + i * 4, y = i / Width;
                int r = pixels[p], g = pixels[p + 1], b = pixels[p + 2];
                // Cool sky and neutral floor. Dark toes have little chroma,
                // but a much smaller blue channel than the ground shadow.
                int x = i % Width;
                bool baseOfBelly = x >= 92 && x < 130 && y > 165;
                foreground[i] = y <= FloorLimit(n, x)
                    && (baseOfBelly || r - b >= (y >= 172 ? 42 : 38) || b <= 14 || (y < 162 && g < 128));
            }
            // A single component seeded inside the belly rejects GIF speckle.
            // Filling only internal islands keeps white teeth and the mouth.
            var main = Visit(foreground, 135 * Width + 100, true);
            var outside = Visit(main, -1, false);
            // The wagging tail briefly meets the right outline of the body,
            // isolating a sliver of sky. Never fill this patch as teeth.
            for (int y = 85; y < 130; y++)
            for (int x = 140; x < 190; x++)
            {
                int i = y * Width + x, p = frame + i * 4;
                if (!main[i] && pixels[p+2] > 165) outside[i] = true;
            }
            int count = 0;
            for (int i = 0; i < Length; i++)
            {
                int x = i % Width, y = i / Width;
                int xx = (n % Columns) * StepX + 2 + x, yy = (n / Columns) * StepY + 2 + y;
                int index = 4 * (yy * StepX * Columns + xx);
                int amount = 0, rr = 0, gg = 0, bb = 0;
                for (int dy = -1; dy <= 1; dy++)
                for (int dx = -1; dx <= 1; dx++)
                {
                    int j = i + dy * Width + dx;
                    if (x + dx < 0 || x + dx >= Width || j < 0 || j >= Length || outside[j]) continue;
                    int w = (dx == 0 ? 2 : 1) * (dy == 0 ? 2 : 1);
                    int p = frame + 4 * j;
                    amount += w;
                    rr += w * pixels[p];
                    gg += w * pixels[p + 1];
                    bb += w * pixels[p + 2];
                }
                if (amount == 0) continue;
                if (amount == 16)
                {
                    Buffer.BlockCopy(pixels, frame + 4*i, atlas, index, 4);
                    count++;
                    continue;
                }
                // Only interpolate the contour from nearby foreground pixels.
                // Leave colour under transparent edges for bilinear sampling.
                atlas[index] = (byte)(rr / amount);
                atlas[index + 1] = (byte)(gg / amount);
                atlas[index + 2] = (byte)(bb / amount);
                atlas[index + 3] = (byte)Math.Clamp((amount - 2) * 21, 0, 255);
            }
            if (count < 7500 || count > 24000)
                throw new InvalidDataException("Unexpected foreground size at frame " + n);
        }
        File.WriteAllBytes(output, atlas);
    }
}
