"use client";

export function SkeletonCard() {
  return (
    <div className="card-premium p-4">
      <div className="h-4 skeleton-shimmer rounded w-3/4 mb-3" />
      <div className="h-3 skeleton-shimmer rounded w-full mb-2" />
      <div className="h-3 skeleton-shimmer rounded w-5/6" />
    </div>
  );
}

export function SkeletonGrid({ count = 3 }) {
  return (
    <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
      {Array.from({ length: count }).map((_, i) => (
        <SkeletonCard key={i} />
      ))}
    </div>
  );
}
